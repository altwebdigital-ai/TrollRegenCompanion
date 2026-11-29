# Troll Regen Companion (TRC) 1.8.4: estudo de usabilidade, UI/UX, contraste e módulos

Estudo só de leitura. Nada foi alterado na pasta do addon. Tudo abaixo vem do código (caminhos relativos a `Interface/AddOns/TrollRegenCompanion`, salvo `SpiritWatch/...`). Não testei nada dentro do jogo. Onde o resultado depende de como o jogo desenha a tela, está marcado **verificar no jogo**.

Observação: `CharacterPanel.lua` e `Core.lua` têm mudanças não commitadas de outra sessão. Os números de linha de `Core.lua` citados aqui são do arquivo como estava no disco durante a leitura.

Tamanhos usados nas contas de layout: janela mínima de 1080 x 680 (`UI/Book.lua:12`) e padrão de 1200 x 700 (`Book.lua:11`). A página de cada aba vai de x = 228 até a borda menos 18 (`Book.lua:552-553`), o que dá **834 px de largura útil no tamanho mínimo** e cerca de 604 px de altura no tamanho padrão.

Contrastes calculados com a fórmula WCAG sobre as cores do tema padrão "Gold & Wine" (`UI/Skin.lua:77-97`). Brilho, grão e gradiente por cima podem mudar um pouco o resultado: **verificar no jogo**.

---

## 1. Tabela por tela

Legenda: **OK** = usar como está; **MELHORAR** = funciona, mas confunde ou falta algo; **QUEBRADO** = tem defeito real ou conteúdo cortado.

| Tela | Para que serve | O que funciona | Quebrado ou pode travar (arquivo:linha) | Informação demais | Falta informação ou caminho | Contraste e cor | Veredito |
|---|---|---|---|---|---|---|---|
| **Início** | Painel de regen ao vivo, alvo de farm, cartão Krol'dok, Otimizar, "O que suas lutas dizem", Primeiros passos | O painel de regen é o mesmo do HUD (`Tabs/Home.lua:112`). Cada caixa recolhe (`Home.lua:435-492`). A tela de boas-vindas aparece só uma vez (`Home.lua:551-563`). O alvo vazio explica o que fazer (`Home.lua:631-637`) | A coluna da direita soma cerca de 620 px (Krol'dok 172 + Otimizar 118 + insights 160 + títulos e espaços, `Home.lua:234, 271, 381, 389`), mais do que os ~604 px da página padrão. "Primeiros passos" (`Home.lua:426-427`) fica com altura negativa e some **até o jogador concluir os passos ou recolher caixas** (**verificar no jogo**). "Farmando: X" fica velho: `farmItem` não é limpo quando o alvo muda pela aba Masmorras (`Home.lua:621-624`, `Dungeons.lua:362-372`). O cartão Krol'dok fica com o título em inglês e as linhas vazias quando `SetSummary` falha (`Home.lua:672-718`, sem `else`) | O cartão "Conjunto de Krol'dok ou mais Espírito?" ocupa o melhor lugar da tela para qualquer jogador (`Home.lua:229-263`), inclusive uma linha fixa sobre o Kungen (`Home.lua:713-714`). O seletor de temas ainda é construído e depois escondido (`Home.lua:116-183`, `474-479`) | A ação principal (vinho) é **"Otimizar agora"** (`Home.lua:291`), uma tarefa de manutenção. Falta uma "próxima ação" do jogo (por exemplo, a próxima melhoria ou o alvo) | O veredito do Krol'dok usa verde nos dois resultados (`Home.lua:679`). O texto diz quem ganha, então a regra cor + texto é cumprida, mas a cor não diferencia nada | **QUEBRADO** (corte na coluna direita, a confirmar) |
| **Lutas** | Histórico de cada luta, por inimigo ou por zona, com filtro e detalhe | Filtro, agrupamento, ordenação e estados vazios honestos (`Tabs/Pulls.lua:290-297`). Morte aparece com cor e com "x" | "Apagar luta" apaga sem confirmar e sem desfazer (`Pulls.lua:224-234`). `/trm wipe` apaga tudo sem confirmar (`Core.lua:972-976`) | "Ticks (a cada 2,02 s)" e "Curado por tick" são detalhes técnicos (`Pulls.lua:327-328`) | **"Curado pela regen" é estimado pelo modelo** (soma de ticks do modelo em `Core.lua:503-537`), mas aparece em verde como fato (`Pulls.lua:174, 323`), sem "estimado". Sem luta selecionada, o painel mostra "-" nos três números (`Pulls.lua:311`) | OK (contrastes de 6 a 11:1) | **MELHORAR** |
| **Buffs e comida** | O que está ativo e o que falta, com a melhor opção por nível | Ativo e "Faltando" com cor e texto (`Tabs/Buffs.lua:104-116`). O aviso de Bloodrage é claro (`Buffs.lua:23-43`) | São só 11 linhas fixas (`Buffs.lua:46`): com "Mostrar opcionais" ligado, as categorias que passarem disso somem sem aviso (**verificar no jogo** quantas categorias existem) | O resumo do topo é uma frase muito longa (`Buffs.lua:91-93`) e pode passar por baixo do botão "Mostrar opcionais", ancorado em -20 (`Buffs.lua:15-21`) (**verificar no jogo**, principalmente em PT) | Nenhuma linha leva a algo que se possa fazer, como comprar a comida ou ir ao vendedor | OK | **MELHORAR** |
| **Equipamento de Espírito** | Melhor item por espaço, com lista, filtros e alvo por espaço | Lista por espaço, esconder item, alvo manual, aviso de varredura em andamento (`Tabs/Gear.lua:257-264`) | **Clique direito esconde o item E põe ou tira o item da lista de desejos.** A linha não define `noRightStar` (`Gear.lua:148-170`), então o `OnMouseUp` de `Skin.ItemRow` também alterna a estrela e escreve no chat (`Skin.lua:1355-1361`). O texto da fórmula é fixo (`Gear.lua:265-266`) e fica errado quando o jogador muda os pesos | São cerca de 15 controles em 3 linhas: Ordenar (4), Raides, Filtro (3), Tipos..., Melhor do nível e Mostrar (4) (`Gear.lua:96-146`) | Se a lista do espaço ficar vazia, não aparece nenhuma mensagem. "Tipos..." fecha o Companion e abre as Opções sem caminho de volta (`Gear.lua:129-133`). "Melhor do nível" é ao mesmo tempo botão e indicador (`Gear.lua:137-142, 311`) | "(+N)" de melhoria aparece em vermelho-alaranjado (`Gear.lua:298`) e a barra do espaço fica vermelha quando existe algo melhor (`Gear.lua:281`): vermelho para uma oportunidade confunde | **QUEBRADO** (clique direito) |
| **Melhor conjunto (BiS)** | Monta o conjunto ideal: regen em combate, sem épicos, limite de acerto, equipamento atual; 1H+escudo ou 2H; nível 60 | Seletor por espaço, trocas manuais, modelo 3D vestido, previsão de regen comparada com agora (`Tabs/Bis.lua:697-709`) | Em "Equipamento atual", clicar num espaço ou numa linha não faz nada e não explica por quê (`Bis.lua:440, 568`). "Desfazer trocas" apaga tudo sem confirmar (`Bis.lua:525-528`) | São 9 botões em 2 linhas no topo, e a nota repete "Clique: trocar" duas vezes (`Bis.lua:534, 719-720`) | **A ordem é por "valor de regen" (Espírito + HP5 x fator), não pela pontuação** (`Bis.lua:49, 67-75`), enquanto Equipamento de Espírito e Melhorias fáceis usam a pontuação com pesos. O jogador pode ver itens diferentes para o mesmo espaço e não há explicação na tela. O seletor mostra "12s 5h" (`Bis.lua:347-348`) sem dizer o que é "s" ou "h" e com o nível sem rótulo (`Bis.lua:345`). Não avisa quando a varredura de itens ainda está rodando | "Regen prevista" é honesta quanto a ser previsão. Nenhum problema de contraste medido | **MELHORAR** |
| **Melhorias fáceis** | Recompensas de missão (garantidas), drops de chefes e itens fabricados que superam o que o jogador usa | Grupos com ícone, botão de alcance +0/+2/+5/+10 (`Tabs/Upgrades.lua:27-36`), botão Mapa ou Farmar, estado vazio honesto (`Upgrades.lua:189-190`) | O aviso "Questie não carregado" fica no fim de uma nota de uma linha só (`Upgrades.lua:41, 153-158`) e provavelmente é cortado (**verificar no jogo**) | A nota do topo junta 4 ideias numa linha | **Sem OneForAll o grupo Fabricado some sem aviso** (`Upgrades.lua:158, 179`). Sem Questie o grupo de missões some e só a nota cortada avisa. "Farmar" aqui define o alvo, mas não o item (`Upgrades.lua:48`), ao contrário de Farmar na Lista de desejos | OK | **MELHORAR** |
| **Lista de desejos** | Itens marcados por espaço, com origem, Farmar, Mapa e Wowhead | Agrupa por espaço, espera o item chegar do servidor (1.8.3), estado vazio com caminho "Achar equipamento de Espírito" (`Tabs/Wishlist.lua:237-240`) | "Conseguido" não tem como ser desmarcado (`Wishlist.lua:205-206`). Um item que o jogo não conhece mostra "item 12345" (`Wishlist.lua:193`) | A dica ao lado do título é muito longa e não quebra linha (`Wishlist.lua:62-66`), então pode passar da borda em PT (**verificar no jogo**) | **O preço some sem explicação quando o Spirit Watch está desligado** (`Wishlist.lua:202-204`). "drop ainda desconhecido" não diz que depende do DungeonJournal, OneForAll ou Questie (`Wishlist.lua:199`) | OK | **MELHORAR** |
| **Calculadora (aba)** | Abre a janela "Compensa trocar?" e lista as últimas comparações | Lista com GANHA / PERDE / EMPATE em cor e texto (`Tabs/Calculator.lua:80-85`) | Com a janela desligada nas Opções, o botão vira "Desligada nas Opções" e fica desabilitado, sem nenhum caminho para religar (`Calculator.lua:102-104`). Comparações digitadas nunca entram no histórico (`CalcWindow.lua:185-188`) | Uma aba inteira só para abrir uma janela e mostrar um histórico | Não diz que a armadura só conta depois de 3 a 5 lutas. A janela diz (`CalcWindow.lua:183`) | O GANHO em `(0.10,0.42,0.18)` sobre o cartão fica em 3,24:1, aceitável só porque é título de 20 px (`CalcWindow.lua:170`) | **MELHORAR** |
| **Masmorras** | Avaliação de solo por chefe, o que falta, mecânicas, dicas com fonte, loot, receitas, tentativas | Acordeão que lembra o que foi recolhido, "(estimativa)" ou "(testado)" na nota (`Tabs/Dungeons.lua:280-284`). **Estado vazio honesto** quando faltam DungeonJournal ou OneForAll (`Dungeons.lua:498-501, 538-540`). Ação principal clara: "Definir como alvo de farm" (`Dungeons.lua:849`) | No tamanho mínimo o painel do chefe fica com cerca de 268 px (lista 250 + chefes 290, `Dungeons.lua:744, 812, 816`). Os dois botões de 126 px enchem a largura toda e "Definir como alvo de farm" em PT provavelmente é cortado (**verificar no jogo**) | Muitas seções. Por padrão ficam abertas "O que você precisa", "O chefe", as dicas e o loot | **Sem DungeonJournal a lista encolhe para as masmorras próprias do addon sem dizer nada** (`Dungeons.lua` lógica:42). Dicas e mecânicas estão só em inglês (`Data/Dungeons.lua:264-269`, sem campo PT) | OK | **MELHORAR** |
| **Talentos** | Árvores reais, builds com fonte, Fúria ou Proteção?, plano próprio | Árvores, próximo ponto, regras do jogo validadas com mensagem (`Tabs/Talents.lua:403-454`) | Os botões Fúria / Proteção / Os meus / Limpar **apagam o plano próprio sem confirmar e sem desfazer** (`Talents.lua:457-459, 642-652`) | O botão "Fúria ou Proteção?" abre um painel longo | Se o cliente não entregar as árvores, elas somem e a aba não explica nada nem sugere `/trc talentcheck` (`Talents.lua:756-757`). Clicar num talento fora de "Minha build" não faz nada e não explica (`Talents.lua:320-325`) | OK | **MELHORAR** |
| **Comandos** | Lista de comandos; o clique põe o comando no chat | O clique preenche o chat (`Tabs/Help.lua:41-46`) | A descrição é cortada sem passar o mouse para ler (`Help.lua:34`) | Lista ainda "ah" em `/trc pulls | ... | ah` (`Data/Help.lua:13`) | **Não existe comando de idioma** (`Core.lua:783-994`) | OK | **MELHORAR** |
| **Novidades** | Changelog | Rola e lista as versões | Nada | Muito texto técnico (várias versões falando do leilão removido) | **Só em inglês**, mesmo com PT ligado (`Tabs/Help.lua:88-98`; `Data/Help.lua:54+` não tem PT) | OK | **MELHORAR** |
| **HUD (janela flutuante)** | Regen em combate e descansando, vida, linha de solo, luta atual, Espírito e hoje, buffs, atalhos | Recolhe partes em combate (`UI/HUD.lua:806-870`), tem predefinições pelo clique direito (`HUD.lua:124-129, 970-1017`) e uma dica honesta sobre o modelo (`HUD.lua:754, 779, 787-791`) | **O único lugar para trocar EN/PT é a pílula de 22x15 px com fonte de 8 px do HUD** (`HUD.lua:243-247, 492-498`). Com o HUD fechado não há outro jeito | Em combate, o padrão só recolhe buffs e atalhos (`HUD.lua:809`). Ficam cabeçalho + cartão + vida + linha de solo + luta atual + Espírito e hoje, cerca de 300 x 294 px | O número grande "13.5 HP/s" não tem "~" nem "estimado" (`HUD.lua:288, 646`). O rótulo "IN COMBAT" aparece também fora de combate (`HUD.lua:73, 654-660`) | No cartão de pergaminho, textos de 10 a 11 px ficam abaixo de 4,5:1: INK_DIM 3,71, AMBER ("QUASE") 3,59, BLOOD 3,96, GREEN_INK ("PRONTO") 4,02 (`HUD.lua:32-37`). Em combate o rótulo fica vermelho (`HUD.lua:659`), cor de alerta para um estado normal. Ícones de 13 px (`HUD.lua:481-489`) | **MELHORAR** |
| **Janela da calculadora** | Arrastar dois itens ou digitar números; veredito em hp/s | Preenche o item usado no espaço, VOCÊ GANHA / PERDE em cor e texto, armadura "ainda não conta" honesto (`UI/CalcWindow.lua:164-184`) | Shift+clique em qualquer item com a janela aberta joga o item na janela, mesmo quando a intenção era só pôr o link no chat (`CalcWindow.lua:393-397`). O código que salvaria comparações digitadas nunca roda (`CalcWindow.lua:106-110`) | Nada | No modo digitado, Força não muda o hp/s (correto), mas a tela não explica | O GANHO fica em 3,24:1 (título grande, passa como texto grande) | **OK** |
| **Opções** | Geral, Aparência, Lista de equipamento, Armas e armaduras, Pesos, Pesos de Fúria/Proteção, Exibição | Cada opção tem dica. Os números são limitados nas caixas (`Options.lua:202-238`) | As páginas são montadas uma vez com o idioma do momento (`Options.lua:528-537`), então depois de trocar EN/PT ficam no idioma antigo até `/reload` (**verificar no jogo**). "Abrir a janela" abre na aba Equipamento, não no Início (`Options.lua:186`) | Duas páginas de pesos com 12 + N caixas | Os pesos aceitam qualquer número, inclusive negativo (`Options.lua:121, 310-316`), e nenhuma aba mostra "pesos personalizados". "Bônus Troll" e "Fração em combate" mudam toda a regen sem aviso (`Options.lua:233-238`). O texto da Aparência diz "também na aba Início", o que é falso desde 1.6.0 (`Options.lua:496`) | OK (`9c9c9c` sobre preto: 7,6:1) | **MELHORAR** |

---

## 2. Clique por clique

Legenda: ✔ funciona e pode ser desfeito · ⚠ funciona, mas confunde · ✖ fica preso, não faz nada ou não tem volta.

### Janela do Companion (Book)
- **Abas da barra lateral** (`Book.lua:546`): ✔ trocam a página sem alternar.
- **Configurações** (`Book.lua:559-567`): ⚠ fecha o Companion e abre as Opções do jogo. Ao fechar as Opções, o Companion não volta.
- **Busca** (`Book.lua:455-465`): ✔ Enter abre o primeiro resultado. ⚠ clicar num resultado do tipo "ITEM" **põe ou tira o item da lista de desejos** (`Book.lua:260`, `293-298`). Avisa só pelo subtítulo "clique: lista de desejos". Dá para desfazer clicando de novo.
- **A- / A+** (`Book.lua:496-499`): ✔ de 80% a 150%. Com 150%, a janela mínima vira cerca de 1620 px de largura e pode não caber na tela (**verificar no jogo**). A janela é presa à tela (`Book.lua:411`).
- **Fechar X** e Esc (`Book.lua:431, 452`): ✔.
- **Faixa de dicas no rodapé** (`Book.lua:601-604`): ✔ o clique mostra a próxima dica. ⚠ dicas só em inglês.
- **Alças de redimensionar** (`Book.lua:617-664`): ✔ respeitam o mínimo.
- **Atalhos do HUD ou da linha de solo para a aba que já está aberta**: ⚠ `OpenBook` alterna e **fecha** o Companion (`Book.lua:702-705`; `HUD.lua:355`).

### Início
- **Janela flutuante** (`Home.lua:103-106`): ✔ mostra ou esconde o HUD e acende quando ele está ligado.
- **[-]/[+] das caixas** (`Home.lua:435-462`): ✔ salvo por personagem.
- **Alvo de farm: Abrir / Melhorias fáceis / Limpar** (`Home.lua:211-222`): ✔ Limpar não pede confirmação, mas é fácil escolher o alvo de novo.
- **Otimizar agora** (`Home.lua:285-291`): ⚠ é a ação principal da tela. ✖ apaga sem volta os nomes de inimigos além de 5 em cada luta (`Optimize.lua:46-55`), embora o texto diga que "suas lutas ficam" (`Home.lua:49`).
- **Modo leve** (`Home.lua:292-296`): ✔ liga e desliga.
- **Botão de cada insight** (`Home.lua:334, 371-377`): ✔ abre Buffs, Lutas ou Equipamento.
- **Primeiros passos: Abrir / De novo** (`Home.lua:402-425`): ✔ quando aparece (ver o corte na seção 1).
- **"Entendi" na boas-vindas** (`Home.lua:528-531`): ✔ e não volta mais.

### Lutas
- **Cada luta / Por inimigo / Por zona**, **Ordenar** (`Pulls.lua:69-89`): ✔.
- **Filtro** (`Pulls.lua:78-82`): ✔ o "x" limpa.
- **Linha de grupo** (`Pulls.lua:104-114`): ✔ entra nas lutas daquele grupo aplicando o filtro. Para voltar, é preciso limpar o filtro.
- **Todas as lutas contra este inimigo** (`Pulls.lua:236-241`): ✔.
- **Apagar luta** (`Pulls.lua:224-234`): ✖ sem confirmação e sem desfazer.

### Buffs e comida
- **Mostrar / Esconder opcionais** (`Buffs.lua:15-21`): ✔.
- **Linhas**: só a dica. ⚠ não levam a lugar nenhum.

### Equipamento de Espírito
- **Linha do espaço** (`Gear.lua:89-92`): ✔ escolhe o espaço.
- **Ordenar** (4), **Raides**, **Esconder acima do nível**, **Equipamento com HP5**, **Mostrar escondidos** (`Gear.lua:103-128`): ✔ ligam e desligam.
- **Tipos...** (`Gear.lua:129-136`): ⚠ fecha o Companion.
- **Melhor do nível** (`Gear.lua:137-142`): ⚠ desfaz a escolha manual e também serve de indicador.
- **Tecido / Couro / Malha / Placas** (`Book.lua:46-79`): ✔ valem para o addon todo.
- **Clique esquerdo no item** (`Gear.lua:166`): ✔ alterna o alvo do espaço.
- **Clique direito no item** (`Gear.lua:162-164` + `Skin.lua:1355-1361`): ✖ **dois efeitos**: esconde o item e põe ou tira a estrela, com mensagem no chat em inglês.
- **Estrela** (`Skin.lua:1320-1322`): ✔.
- **Shift+clique**: ✔ link no chat.

### Melhor conjunto (BiS)
- **Regen em combate / Sem épicos / Limite de acerto / Equipamento atual** (`Bis.lua:488-496`): ✔.
- **Uma mão + escudo / Duas mãos** (`Bis.lua:498-506`): ✔.
- **Incluir raides** (`Bis.lua:507-513`): ✔.
- **Nível 60** (`Bis.lua:515-523`): ✔ e troca "Equipamento atual" por "Regen em combate".
- **Clique no espaço ou na linha** (`Bis.lua:434-446`, `561-574`): ✔ abre o seletor. ✖ em "Equipamento atual" não faz nada e não diz por quê.
- **Clique direito no espaço ou na linha**: ✔ volta à escolha automática.
- **Seletor: linha** (`Bis.lua:318-323`) e **Automático (melhor)** (`Bis.lua:356-360`): ✔.
- **Desfazer trocas** (`Bis.lua:525-528`): ✖ apaga todas as trocas sem confirmar.

### Melhorias fáceis
- **Até +N níveis** (`Upgrades.lua:27-36`): ✔ alterna entre 0, 2, 5 e 10.
- **Mapa** (missão ou vendedor) (`Upgrades.lua:46-47`): ✔ quando existe dado. O botão some se não houver quem dá a missão ou vendedor (`Upgrades.lua:122, 128`).
- **Farmar** (chefe) (`Upgrades.lua:48`): ✔ define o alvo. ⚠ não marca o item como "Farmando".
- **Clique direito na linha**: ✔ estrela (comportamento pensado).

### Lista de desejos
- **Farmar** (`Wishlist.lua:71-77`): ✔ define o alvo e o item. Sem chefe conhecido, só escreve no chat.
- **Mapa** (`Wishlist.lua:72-73`): ✔ precisa do Questie.
- **Wowhead** (`Wishlist.lua:86-89`): ✔ abre uma caixa para copiar o link.
- **Clique direito na linha ou estrela**: ✔ tira da lista e pode ser posto de volta.
- **Achar equipamento de Espírito** (estado vazio): ✔.
- **"Conseguido"**: ✖ não tem como desmarcar.

### Calculadora (aba) e janela
- **Abrir a janela** (`Calculator.lua:41-43`): ✔. ✖ desabilitado quando a calculadora está desligada, sem caminho para religar.
- **Linha do histórico** (`Calculator.lua:69-71`): ✔ reabre com o item novo. ⚠ refaz a comparação com o que o jogador usa **agora**, não com o item da comparação original.
- **Arrastar itens / Digitar números** (`CalcWindow.lua:309-313`): ✔.
- **Espaço: arrastar, clicar com item no cursor, clique direito para esvaziar** (`CalcWindow.lua:250-254`): ✔.
- **Shift+clique em qualquer lugar com a janela aberta**: ⚠ põe o item na janela (`CalcWindow.lua:393-397`).

### Masmorras
- **Linha da masmorra e linha do chefe** (`Dungeons.lua:705-716`, `752-755`): ✔.
- **Definir como alvo de farm / Limpar alvo de farm** (`Dungeons.lua:838-849`): ✔ alterna.
- **Tabela de loot** (`Dungeons.lua:857-862`): ✔ a janela tem estrela, Shift+clique e dica.
- **Cabeçalhos do acordeão** (`Dungeons.lua:171-174`): ✔ lembrados entre sessões.
- **Link** (`Dungeons.lua:201-224`, `245`): ✔ caixa para copiar.
- **Limpar alvo** e **Melhorias fáceis** no topo (`Dungeons.lua:692-699`): ✔.

### Talentos
- **Seletor de build** e **linhas do menu** (`Talents.lua:498-536`): ✔.
- **Fúria ou Proteção?** (`Talents.lua:540-545`): ✔ abre e fecha.
- **Clique no talento** (`Talents.lua:320-325`): ✔ só em "Minha build". ⚠ nas outras builds não faz nada e não explica.
- **Fúria / Proteção / Os meus / Limpar** (`Talents.lua:642-652`): ✖ apagam o plano sem confirmar.

### Comandos e Novidades
- **Linha de comando** (`Help.lua:41-46`): ✔ põe o comando no chat. Comandos que apagam (`/trm wipe`, `/trm reset`) só rodam depois do Enter.
- **Novidades**: sem controles.

### HUD
- **Fechar X** (`HUD.lua:478`): ✔ volta com `/trm`, pelo minimapa ou pelo Início.
- **Engrenagem** (`HUD.lua:481-483`): ✔ abre as Opções.
- **Livro** (`HUD.lua:484-486`): ✔ abre o Início, ⚠ alternando.
- **Moeda** (`HUD.lua:487-491`): ✔ abre ou fecha a calculadora.
- **EN/PT** (`HUD.lua:492-498`): ✔ refaz o Companion. ⚠ é o único lugar para trocar o idioma e o botão é minúsculo.
- **Cabeçalhos das seções** (`HUD.lua:224-231`): ✔ clique esquerdo recolhe, clique direito abre o menu.
- **Menu: caixas de seleção, predefinições, Mais opções...** (`HUD.lua:980-1003`): ✔. ⚠ o menu fecha 0,6 s depois que o mouse sai (`HUD.lua:1005-1009`).
- **Ícones de buff** (`HUD.lua:543`): ✔ abrem Buffs.
- **Atalhos** (6) e **cadeado** (`HUD.lua:407-415`): ✔. Não há atalho para Lista de desejos nem para Melhorias fáceis.
- **Linha de solo** (`HUD.lua:355`): ✔ abre Masmorras, ⚠ alternando.
- **Arrastar** (`HUD.lua:457-463`): ✔ respeita o cadeado.

### Opções
- **Caixas de seleção e números** (`Options.lua:84-144`): ✔. Os números valem com Enter ou ao sair da caixa, e Esc volta o valor.
- **Restaurar valores / Restaurar Fúria / Restaurar Proteção / Automático** (`Options.lua:288-292, 319-322, 345-346`): ✖ sem confirmar e sem desfazer (os valores personalizados se perdem).
- **Reler os dados de itens do jogo** (`Options.lua:261-264`): ✔ roda em segundo plano.
- **Cartões de tema** (`Options.lua:498-505`): ✔ aplicam na hora. Bloqueados em combate (`Book.lua:808-811`).
- **Usar a fonte do jogo** (`Options.lua:515-522`): ✔. As fontes novas só carregam depois de reiniciar o jogo, e o texto avisa.

### Minimapa
- Clique esquerdo mostra o HUD, clique direito abre o Companion, arrastar move o botão (`Minimap.lua:44-46`): ✔.

---

## 3. A crítica externa, ponto a ponto

| # | Ponto | Veredito | Evidência |
|---|---|---|---|
| 1 | Quatro lugares respondem "o que vestir agora?" | **CONFIRMADO, e são mais de quatro** | Equipamento de Espírito (`Tabs/Gear.lua`), BiS (`Tabs/Bis.lua`), Melhorias fáceis (`Tabs/Upgrades.lua`) e Spirit Watch > Upgrades (`SpiritWatch/HANDOFF.md`, "Upgrades (cards...)"). Também respondem: a dica do item "Melhoria: +N" (`Tooltip.lua:102`), a Calculadora, "Loot de Espírito / HP5" em Masmorras (`Dungeons.lua:431-458`) e o insight "Equipamento" (`Insights.lua:198`). **E respondem com regras diferentes**: o BiS ordena por valor de regen (`Bis.lua:67-75`); Equipamento de Espírito, Melhorias fáceis, dicas e Spirit Watch usam a pontuação com pesos (`Gear.lua:265`, `Upgrades.lua:153`); a Calculadora usa hp/s (`CalcWindow.lua:90-97`). São três unidades diferentes para "melhor" |
| 2 | Lista de desejos e Melhorias sobrepõem o Spirit Watch | **CONFIRMADO para a Lista; PARCIAL para Melhorias** | O Spirit Watch tem uma aba "Wishlist" própria com a lista do TRC, preço, melhoria e vendedores (`SpiritWatch/Core.lua:25`, `Ledger.lua:514-518`), e estrela nos cartões (`SpiritWatch/Core.lua:28`, `UI.lua:323-391`). O TRC também mostra o preço do Spirit Watch na sua lista (`Wishlist.lua:202-204`). Nas Melhorias, as fontes são diferentes (TRC: missão, chefe e fabricado; SW: leilão) e os dados não se repetem. O conceito e o nome "melhorias" se repetem em dois addons |
| 3 | O arquivo da antiga aba de leilão ainda vai junto, fora do .toc | **REFUTADO** | `UI/Tabs/` não tem `AuctionHouse.lua`. Comparei `git ls-files '*.lua'` com o .toc e todos os arquivos `.lua` rastreados estão no .toc. Sobrou só o resto: `AH.lua` (está no .toc e é a pontuação base, com nome enganoso, `AH.lua:4-9`), "ah" na lista de comandos (`Data/Help.lua:13`), `TAB_PT.ah` (`Book.lua:721`), textos não usados `o_ah` (`HUD.lua:86, 103`), frases antigas do leilão no Locale (`Locale.lua:76, 100-105`) e comentários antigos (`Options.lua:4-5`, `Book.lua:9`) |
| 4 | O HUD virou um painel grande e difícil de ler no meio da luta | **CONFIRMADO** | Em combate, o padrão só recolhe buffs e atalhos (`HUD.lua:806-812`). Ficam cabeçalho com 4 ícones e a pílula EN, o cartão (regen, vida, linha de solo) e as seções Luta atual e Espírito e hoje, cerca de 300 x 294 px pelas alturas de `HUD.lua:889-931`. A linha de solo, com "falta +40 de Espírito" em vermelho, continua em combate. As predefinições compactas existem (`HUD.lua:124-129`), mas só pelo clique direito |
| 5 | As dicas (tooltips) em PT ainda estão em inglês | **REFUTADO para as dicas; CONFIRMADO para outros textos** | As dicas das abas, do HUD, das Opções e dos itens usam `L2` ou passam por `TRM.Translate` (`Skin.lua:999`, `Tooltip.lua:98-135`, `SpecCompare.lua:221-238`). O HANDOFF está desatualizado. **Continuam em inglês com PT ligado:** Novidades (`Tabs/Help.lua:88-98`), dicas e mecânicas de chefe e a faixa de dicas (`Data/Dungeons.lua:264+`, sem PT), a mensagem do clique direito na estrela (`Skin.lua:1359-1360`), o rodapé "1-9 of 40" das listas (`Skin.lua:1512`), "Pull in <zona>" e "Unknown" (`Core.lua:479`), `/trm set`, talentcheck e status (`Core.lua:803-809, 840, 987-989`). Faltam acentos em "Alianca" (`Skin.lua:172`) e "Classico" (`Skin.lua:158`). As Opções não trocam de idioma até `/reload` (`Options.lua:528-537`, **verificar no jogo**) |
| 6 | A regen é um modelo medido no 60, mas aparece como certeza | **CONFIRMADO em parte** | A dica é honesta: "estimativa", "calculada pelo seu Espírito" e "medida no 60, fica alta" (`HUD.lua:754, 779, 787-791`). Também há calibração com os seus ticks de descanso (`Smart.lua:154`, `Core.lua:286`). **Mas** o número grande do HUD não tem "~" (`HUD.lua:646`). "Curado pela regen" nas Lutas é a soma do modelo (`Core.lua:503-537`) mostrada como fato (`Pulls.lua:174, 323`). O tempo para encher a vida é do modelo (`HUD.lua:677-680`). O BiS mostra "Regen prevista" (`Bis.lua:705`), que está correto |
| 7 | Seções que dependem de Questie ou OneForAll ficam vazias sem explicar | **PARCIAL** | Explicam: o loot de Masmorras (`Dungeons.lua:498-501`), as receitas (`Dungeons.lua:538-540`) e a opção da dica de missão ("Precisa do Questie", `Options.lua:381`). **Não explicam:** o grupo Fabricado sem OneForAll (`Upgrades.lua:179`), o grupo de missões sem Questie (só a nota cortada, `Upgrades.lua:157`), a lista de masmorras sem DungeonJournal (`Dungeons.lua` lógica:42), "drop ainda desconhecido" (`Wishlist.lua:199`), o preço sem Spirit Watch (`Wishlist.lua:202-204`) e o botão Mapa que some sem motivo visível (`Upgrades.lua:122`, `Wishlist.lua:215`) |
| 8 | Os pesos podem ser editados nas Opções e o jogador pode quebrar o BiS sem perceber | **REFUTADO para o BiS; CONFIRMADO para o resto** | O BiS ordena por Espírito + HP5 x fator e os pesos só desempatam (x0,001) (`Bis.lua:49, 67-75`). Os pesos mudam Equipamento de Espírito, Melhorias fáceis, dicas "+N", "+score" em Masmorras, o rodapé da Calculadora e as melhorias do Spirit Watch, **sem validação** (aceita negativo, `Options.lua:121, 310-316`; `Core.lua:904-913`) e **sem aviso nas abas**. O texto da fórmula fica errado (`Gear.lua:265-266`). **O que mexe no BiS de verdade** são "Bônus Troll" e "Fração em combate" (`Options.lua:233-238`, `Core.lua:282-289`), editáveis sem aviso, e `/trm set` sem limite (`Core.lua:981-990`) |

---

## 4. Sobreposição com o Spirit Watch e quem responde o quê

### Onde os dois se sobrepõem hoje
| Assunto | TRC | Spirit Watch |
|---|---|---|
| Lista de desejos | Aba própria: origem, Farmar, Mapa, Wowhead, preço do SW (`Tabs/Wishlist.lua`) | Aba própria com a mesma lista: preço, preço normal, melhoria, vendedores, oferta (`SpiritWatch/Ledger.lua:514+`, `Core.lua:25`) |
| "Melhorias" | Melhorias fáceis: missão, chefe e fabricado (`Tabs/Upgrades.lua`) | Upgrades: o que está no leilão (`SpiritWatch/UI.lua`) |
| Pontuação | Dono (`Gear.lua`, `AH.lua` Baseline) | Usa a pontuação do TRC (`SpiritWatch/Market.lua:441-455`) |
| BiS | Dono (`Bis.lua`) | Usa o BiS para os avisos de preço baixo (`SpiritWatch/Market.lua:529`) |
| Idioma | Pílula no HUD | `/sw lang` próprio (HANDOFF do SW) |
| Avisos | Toast da lista de desejos (`Wishlist.lua:83+`) | Dispara esses toasts para "à venda" e "barato" (`Market.lua:508-584`) |

### Proposta de divisão
- **TRC responde "o que vestir e por quê".** Pontuação única, BiS, melhor item por espaço, de onde vem cada item (missão, chefe, fabricado), alvo de farm, calculadora e a **lista de desejos como dado único** (o TRC continua dono do `TRM.Wish`).
- **Spirit Watch responde "onde comprar e por quanto".** Melhorias no leilão, preços, vendedores, oferta e avisos de preço.
- **Lista de desejos:** uma lista com duas vistas. No TRC, colunas "Como conseguir" (Farmar, Mapa) e um estado explícito de preço: "Spirit Watch desligado: ative para ver preço" ou um botão "Ver no leilão" que abre a aba Wishlist do SW. No SW, só as colunas de mercado. Assim cada aba tem uma pergunta própria.
- **Nomes:** "Melhorias fáceis" vira "Fontes garantidas" (ou "Missão, chefe e craft"). No SW, "Melhorias no leilão". No TRC, um grupo final "No leilão (Spirit Watch): N itens" com botão. É um caminho, sem copiar dados.
- **Uma régua só para "melhor":** escolher hp/s (o mesmo do BiS e da Calculadora) e mostrar a pontuação só como detalhe. Isso tira a contradição entre BiS e Equipamento de Espírito e vale também para o SW, que lê a pontuação do TRC.
- **Idioma:** uma única preferência compartilhada (o SW lê `TRM.db.lang`) e `/trc lang` como comando oficial.

---

## 5. Lista de correções por prioridade

Esforço: **S** = até 1 hora, **M** = meio dia, **L** = um dia ou mais.

### P1: quebrado (corrigir primeiro)
| # | Arquivo | Mudança | Esforço |
|---|---|---|---|
| 1 | `UI/Tabs/Gear.lua:148-150` | Na `makeRow` da lista de itens, pôr `r.noRightStar = true`. Hoje o clique direito esconde o item e mexe na estrela ao mesmo tempo (`Skin.lua:1355-1361`) | S |
| 2 | `UI/Tabs/Home.lua:229-427` | A coluna direita passa da altura da página no tamanho padrão e "Primeiros passos" some (**verificar no jogo**). Levar "Primeiros passos" para a coluna esquerda (no lugar do seletor de temas escondido) ou recolher o Krol'dok por padrão. Talvez seja preciso aumentar `MIN_H` (`Book.lua:12`) | M |
| 3 | `UI/HUD.lua:492-498`, `Core.lua:783+`, `Options.lua:182-239` | O idioma só muda pela pílula do HUD. Criar `/trc lang`, pôr uma escolha "Idioma" em Opções > Geral e reconstruir as páginas das Opções (ou avisar "/reload") quando o idioma mudar (`Options.lua:528-537`) | M |
| 4 | `UI/Tabs/Pulls.lua:224-234`, `Core.lua:972-976`, `UI/Tabs/Talents.lua:457-459` | Ações sem volta: Apagar luta, `/trm wipe`, Limpar/Fúria/Proteção/Os meus no plano de talentos. Pedir confirmação (StaticPopup) ou oferecer "Desfazer" por 10 s (guardar a cópia anterior) | M |
| 5 | `Dungeons.lua:362-372` (lógica), `UI/Tabs/Home.lua:621-624`, `UI/Tabs/Wishlist.lua:207` | `farmItem` fica velho. Em `D:SetTarget`, limpar `TRM.char.farmItem` quando o novo alvo não é o chefe que solta esse item, ou quando o alvo é limpo | S |
| 6 | `UI/Tabs/Gear.lua:265-266` | A fórmula na tela é fixa. Montá-la com `TRM:Weights()` e mostrar "(pesos personalizados)" quando `db.weights` não estiver vazio | S |
| 7 | `UI/Tabs/Calculator.lua:102-104` | O botão desabilitado não leva a lugar nenhum. Deixar o botão ativo como "Ligar a calculadora" (liga `db.calcWindow` e abre a janela) | S |

### P2: confuso
| # | Arquivo | Mudança | Esforço |
|---|---|---|---|
| 8 | `UI/HUD.lua:288, 646`, `UI/Tabs/Pulls.lua:174, 323` | Marcar o modelo: "~13,5 HP/s" ou um subtítulo "estimado" no HUD, e "Curado pela regen (estimado)" nas Lutas. Quando houver calibração, mostrar "calibrado" (`Smart.lua:154`) | S |
| 9 | `UI/HUD.lua:806-812` | Em combate, recolher por padrão também `pull`, `stats` e a linha de solo: fica só regen + vida, com o número grande | S |
| 10 | `UI/HUD.lua:73, 654-660` | Rótulo: "REGEN EM COMBATE" fixo, e "LUTANDO 0:23" só em combate, em cor neutra. Hoje aparece "IN COMBAT" fora de combate e o rótulo fica vermelho em combate | S |
| 11 | `UI/HUD.lua:32-37` | Contraste no pergaminho: INK_DIM para `(0.32,0.22,0.11)` (5,3:1), AMBER para `(0.40,0.24,0.00)` (4,6:1), BLOOD para `(0.52,0.06,0.04)` (5,0:1), GREEN_INK para `(0.03,0.30,0.10)` (5,0:1). Os mesmos tons em `CalcWindow.lua:170-173` | S |
| 12 | `UI/Skin.lua:968` | O texto de botão desabilitado fica em 2,65:1. Usar `(0.62,0.58,0.50)` (4,9:1) | S |
| 13 | `UI/Tabs/Bis.lua:67-75` + `Gear.lua` + `Upgrades.lua` + `Tooltip.lua` | Uma régua só (hp/s) para "melhor", ou uma linha fixa no BiS: "ordenado por regen; Equipamento de Espírito usa a pontuação" | L (régua única) / S (explicar) |
| 14 | `UI/Tabs/Upgrades.lua:153-183`, `Dungeons.lua` (lógica) `:42`, `UI/Tabs/Wishlist.lua:199-204` | Estados honestos por dependência: linha de grupo "Missões: Questie desligado, ative para ver recompensas" e "Fabricado: OneForAll desligado". Rodapé em Masmorras: "Só N masmorras: ative o DungeonJournal para ver todas". Na lista, "Preço: Spirit Watch desligado" e "Origem: precisa de DungeonJournal, OneForAll ou Questie" | M |
| 15 | `Options.lua:121, 302-323`, `Core.lua:904-913, 981-990` | Validar os pesos (mínimo 0, máximo 10), limitar `/trm set` como as Opções já fazem, e mostrar um selo "pesos personalizados" em Equipamento de Espírito, Melhorias e Calculadora. Avisar "muda toda a regen" em Bônus Troll e Fração em combate | S |
| 16 | `UI/Tabs/Home.lua:285-291` | Tirar "Otimizar agora" do papel de ação principal e levar para Configurações. A ação principal do Início vira "Próxima melhoria" ou "Abrir alvo" | M |
| 17 | `UI/Tabs/Home.lua:229-263, 713-714` | Mostrar o cartão Krol'dok só quando o jogador usa 1 peça ou mais, ou está perto do nível do conjunto. A linha do Kungen vai para a dica | S |
| 18 | `UI/Book.lua:559-563`, `UI/Tabs/Gear.lua:129-133` | Configurações e Tipos... fecham o Companion. Ao fechar o painel de Opções, reabrir o Companion na aba anterior (hook em `SettingsPanel` OnHide) | M |
| 19 | `Options.lua:186` | "Abrir a janela" deve abrir o Início, não Equipamento | S |
| 20 | `Options.lua:496` | Tirar "(também na aba Início)", que é falso | S |
| 21 | `UI/Tabs/Dungeons.lua:744, 812, 816` | No tamanho mínimo o painel do chefe tem 268 px. Recolher a lista de masmorras quando um chefe é escolhido, ou estreitar as listas para 200/230 (**verificar no jogo** o corte de "Definir como alvo de farm") | M |
| 22 | `UI/Tabs/Gear.lua:96-146` | Juntar Raides, Mostrar escondidos e Tipos... num botão "Filtros" que abre um menu. Separar "Melhor do nível" (ação) de "automático" (indicador) | M |
| 23 | `UI/Tabs/Bis.lua:301, 345-349` | No seletor, trocar "12s 5h" por "12 Esp  5 HP5" e pôr cabeçalho de colunas "Nível / Item / Esp HP5 / Δ hp/s combate / fora" | S |
| 24 | `UI/Tabs/Bis.lua:440, 568` e `UI/Tabs/Talents.lua:320-325` | Clique sem efeito: em "Equipamento atual", dica "Escolha um conjunto para trocar itens". Num talento fora de "Minha build", dica "Mude para Minha build para planejar" | S |
| 25 | `UI/Tabs/Talents.lua:756-757` | Estado vazio quando as árvores não chegam: "O jogo não entregou as árvores. Use /trc talentcheck e mande o resultado" | S |
| 26 | `UI/Book.lua:702-705` | Atalhos e linha de solo: chamar `OpenBook(tab, true)` para não fechar quando a aba já está aberta | S |
| 27 | `UI/Tabs/Bis.lua:525-528`, `Options.lua:288-292, 319-322, 345-346` | Desfazer trocas e Restaurar pesos: pedir confirmação | S |
| 28 | `UI/Tabs/Wishlist.lua:205-206` | "Conseguido" sem volta: no clique direito, oferecer "Ainda preciso" | S |
| 29 | `UI/Tabs/Buffs.lua:46` | De 11 linhas fixas para `Skin.List` (rola) (**verificar no jogo** se existem mais de 11 categorias) | S |
| 30 | `Optimize.lua:46-55`, `UI/Tabs/Home.lua:49` | Dizer no texto que os nomes de inimigos além de 5 por luta são apagados, ou parar de apagar | S |

### P3: acabamento
| # | Arquivo | Mudança | Esforço |
|---|---|---|---|
| 31 | `Data/Help.lua:54+`, `UI/Tabs/Help.lua:88-98` | Novidades em PT (um campo `itemsPt`) ou ao menos a linha "Novidades só em inglês" | M |
| 32 | `Data/Dungeons.lua:264+`, `UI/Book.lua:96` | Dicas e mecânicas em PT (`shortPt`/`textPt`), ou o selo "(dica em inglês)" | L |
| 33 | `UI/Skin.lua:1359-1360, 1512`, `Core.lua:479` | Textos que faltam em PT: mensagem da estrela, "%d-%d of %d" e "Pull in" / "Unknown" | S |
| 34 | `UI/Skin.lua:158, 172` | "Alianca" para "Aliança", "Classico" para "Clássico" | S |
| 35 | `UI/Tabs/Home.lua:116-183, 474-479`; `HUD.lua:86, 103`; `Locale.lua:76, 100-105`; `Book.lua:9, 721`; `Data/Help.lua:13, 41-42`; `Options.lua:4-5, 399-401`; `CalcWindow.lua:106-110`; `Core.lua:957` (`status` repetido, nunca alcançado) | Limpar código e textos mortos e comentários desatualizados | S |
| 36 | `UI/Skin.lua:73, 143-170` | Os temas "arcane" e "classic" existem mas não estão em `THEME_ORDER`. Pela regra "parecer o jogo", vale **oferecer "Blizzard Classic"** ou apagar os dois | S |
| 37 | `UI/HUD.lua:243-247, 481-489` | Áreas de clique maiores: ícones de 13 para 16 px, pílula EN/PT com fonte de 10 px | S |
| 38 | `UI/Tabs/Help.lua:34` | Comandos: passar o mouse lê a descrição inteira (`Skin.HoverText` não serve dentro de botão; usar `OnEnter` da linha) | S |
| 39 | `UI/Tabs/Wishlist.lua:62-66` | A dica longa vai para uma segunda linha com largura definida (**verificar no jogo** em PT) | S |
| 40 | `UI/Tabs/Gear.lua:281, 298` | Melhoria disponível em dourado ("+N", alvo) em vez de vermelho; vermelho fica só para "acima do seu nível" | S |
| 41 | `UI/Tabs/Pulls.lua:311` | Sem luta escolhida, esconder os três números em vez de mostrar "-" | S |
| 42 | `AH.lua` | Renomear para `Score.lua` exige reiniciar o jogo e mexer no .toc do SW. Avaliar com cuidado, porque o SW depende de `TRM.AH` | S (código) / risco |

---

## 6. Proposta de navegação mais enxuta (apenas sugestão)

Hoje são 12 abas mais Configurações (`Book.lua:117-130`). Proposta com **6 abas**, cada uma com uma pergunta e uma ação principal:

| Nova aba | Junta | Pergunta | Ação principal |
|---|---|---|---|
| **Início** | Início sem o Otimizar e com o Krol'dok condicional | "Como estou agora e o que faço a seguir?" | "Próxima melhoria" ou "Abrir alvo" |
| **Regen** | Lutas + Buffs e comida (botão segmentado "Lutas \| Buffs") | "Quanto curei e o que está faltando?" | Lutas: nenhuma. Buffs: "Mostrar opcionais" |
| **Equipamento** | Equipamento de Espírito + BiS + Melhorias fáceis + Calculadora (segmentado "Por espaço \| Conjunto \| Fácil de pegar \| Comparar") e Lista de desejos como quinta vista ou painel lateral | "O que vestir e de onde vem?" | Conjunto: "Desfazer trocas". Fácil: "Mapa/Farmar". Comparar: "Abrir a janela" |
| **Masmorras** | Igual | "Dá para solar? O que falta?" | "Definir como alvo de farm" |
| **Talentos** | Igual | "Onde vai meu próximo ponto?" | Nenhuma (o plano usa os botões da barra) |
| **Ajuda** | Comandos + Novidades + atalho para Configurações | "Como faço X? O que mudou?" | Nenhuma |

O que isso resolve:
- A pergunta "o que vestir?" fica num lugar só. O Spirit Watch aparece como mais uma fonte ("No leilão") com botão, sem repetir a lista.
- A Calculadora deixa de ocupar uma aba só para abrir uma janela.
- A barra lateral cai de 13 para 7 entradas. Sobra espaço e sai a necessidade de 4 grupos de rótulo.
- `ShowTab` (`Book.lua:100-114`) e `TAB_DEFS` continuam iguais; as vistas internas viram `Skin.Segmented`, que o addon já usa nas Lutas e na Calculadora.

Risco: as abas novas reusam os mesmos `Build*/Refresh*`, mas várias páginas assumem a página inteira (Equipamento de Espírito a partir de x = 262, BiS com o painel de 380 px). Colocar tudo debaixo de uma faixa segmentada pede cerca de 26 px de altura. Antes de mudar, **verificar no jogo** se o BiS e Equipamento de Espírito ainda cabem em 680 px de altura.

---

### O que eu não pude verificar
- Nada foi visto no jogo: cortes de texto, larguras dos rótulos em PT, a altura real da coluna direita do Início e o contraste com brilho e grão por cima.
- Não li `Insights.lua`, `Smart.lua`, `Scanner.lua` e `QuestSource.lua` inteiros; li só os trechos citados.
- Não auditei `CharacterPanel.lua` porque outra sessão está mexendo nele agora.
- No Spirit Watch li só o HANDOFF, o .toc e as referências ao TRC. Não li a interface inteira dele.
