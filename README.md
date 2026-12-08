# Kiwi Empire

Jogo de airsoft em primeira pessoa feito para a disciplina **Técnicas Avançadas de Desenvolvimento de Jogos**: começou na Atividade 1 (airsoft), ganhou o mundo procedural na Atividade 3 e virou o trabalho final, com geração procedural dentro das missões (veja [Trabalho final](#trabalho-final---geração-procedural-na-partida)).

Você é um operador infiltrado em bases do império kiwi. As armas são de airsoft e as BBs são simuladas de verdade: arrasto do ar, efeito Magnus do hop-up, massa da esfera e energia da mola. Dá para jogar sozinho ou em dupla na mesma rede.

## Integrantes

- Nathan Araújo Marques
- Fellipe Zanathan dos Santos Souza
- Daniel Coelho dos Santos

## Vídeo de demonstração

https://youtu.be/s6a-WY6TWhE

## Download

Não precisa instalar nada, é só extrair e abrir.

| Sistema | Arquivo |
|---|---|
| Windows | [tecnicas-avancadas-windows.zip](https://github.com/NovaDrake76/tecnicas-avancadas/releases/latest/download/tecnicas-avancadas-windows.zip) |
| Linux | [tecnicas-avancadas-linux.zip](https://github.com/NovaDrake76/tecnicas-avancadas/releases/latest/download/tecnicas-avancadas-linux.zip) |

- **Windows:** extraia o zip e abra `tecnicas-avancadas.exe`.
- **Linux:** extraia o zip, rode `chmod +x tecnicas-avancadas.x86_64` e abra o executável.

Os arquivos `.pck` e a biblioteca `libterrain` precisam ficar na mesma pasta do executável.

## Motor e versão

- **Godot 4.7.2** (renderizador Forward+), scripts em **GDScript**
- Física: **Jolt Physics**, a 120 ticks por segundo
- Terreno: addon [Terrain3D](https://github.com/TokisanGames/Terrain3D) 1.0.2

Para abrir o projeto, importe a pasta no Godot 4.7.2 e aperte F5. A cena inicial é o menu (`UI/main_menu.tscn`).

## Objetivo do jogo

Cada missão acontece em uma base inimiga e tem objetivos próprios. Nas três missões atuais o objetivo é entrar, roubar um item (uma maleta ou um registro) e chegar no ponto de extração. Não é obrigatório derrubar todos os inimigos, e jogar escondido vale mais do que sair atirando.

Se um kiwi vê o jogador, ele tem alguns segundos de chamada no rádio antes de avisar a base. Derrubar ele nesse tempo mantém o silêncio. Se o alarme sobe, a guarnição inteira vai atrás do último lugar em que o jogador foi visto, e uma ave corre até a sirene para chamar reforços.

A missão falha se o jogador fica sem vida. Em dupla, quem cai pode ser levantado pelo parceiro, e a missão só falha se os dois caírem.

## Regra de progressão

- O jogo começa no esconderijo, que tem a bancada de armas, o estande de tiro e o quadro de missões.
- As missões 1 e 2 começam abertas. **Cada missão concluída libera a próxima.**
- No fim da missão o jogador recebe uma nota de F até A+, calculada com três pesos: furtividade (40%), precisão (30%) e tempo em relação ao tempo par da missão (30%).
- A pontuação vira dinheiro na bancada, usado para comprar molas, motores, BBs mais pesadas, carregadores e armas novas.
- Repetir uma missão só paga a diferença em relação à melhor pontuação anterior, então melhorar compensa e só repetir não.

| Missão | Fase | Objetivo |
|---|---|---|
| 1 | The Motor Pool | Achar e pegar a maleta do telêmetro no pátio e sair pela saída marcada |
| 2 | The Ridge Post | Achar e pegar a outra maleta no posto do morro e sair pela saída marcada |
| 3 | The Village | Achar e pegar o registro de sinais na vila e sair pela saída marcada |

Onde ficam o item e a saída muda a cada partida (veja o trabalho final).

## Controles

| Tecla | Ação |
|---|---|
| W A S D | Andar |
| Mouse | Olhar |
| Espaço | Pular |
| Shift | Correr |
| Ctrl (segurar) | Agachar |
| Z | Deitar |
| Alt + A / D | Inclinar para o lado |
| Botão esquerdo | Atirar |
| Botão direito | Mirar |
| Roda do mouse | Ajustar o hop-up (com o binóculo levantado, é o zoom) |
| F | Trocar o modo de tiro (semi / auto) |
| R | Recarregar |
| R (segurar) | Olhar o carregador da arma e os que estão na bolsa |
| 1 a 5 | Escolher a arma |
| Q / Tab | Próxima arma / arma anterior |
| E | Interagir (pegar munição, objetivos, carregar corpos, levantar o parceiro) |
| V | Nocaute silencioso pelas costas |
| B | Binóculo |
| G | Arremessar a granada |
| Botão do meio | Marcar um ponto para o parceiro |
| Esc | Pausa e opções |
| Enter | Pular o briefing / fechar a tela de resultado |

## Armas

| Arma | Tipo | Energia | Cadência | Modos |
|---|---|---|---|---|
| KESTREL | Fuzil elétrico (AEG) | 1,50 J | 5 disparos/s | semi e auto |
| SHRIKE | Espingarda (pump), 3 esferas por cartucho | 1,50 J por cartucho | 1,5 disparos/s | semi |
| HARRIER | Pistola pesada (gás) | 0,90 J | 5 disparos/s | semi |
| MERLIN | Pistola automática (gás) | 0,81 J | 20 disparos/s | semi e auto |
| OSPREY | Fuzil de ferrolho com luneta | 2,25 J | 0,75 disparos/s | semi |

O jogador começa com a KESTREL e a HARRIER. As outras são compradas na bancada.

## Decisões de modelagem

**Energia e velocidade.** A energia do disparo vem da mola: `E = ½ · k · x²`. A velocidade de saída é calculada a cada tiro com a massa da BB que está no carregador: `v = √(2E / m)`. Nenhuma velocidade é fixa no código. Com a mola padrão (1,5 J), uma BB de 0,20 g sai a 122 m/s e uma de 0,32 g sai a 97 m/s.

**Arrasto.** Cada BB é um corpo rígido com massa real (0,20 g a 0,32 g) e raio real de 3 mm. A cada tick aplicamos `F = ½ · ρ · Cd · A · v²` no sentido contrário à velocidade, com ρ = 1,225 kg/m³ e Cd = 0,47 (esfera).

**Hop-up (Magnus).** O backspin gera uma força perpendicular à velocidade, proporcional a `√v · BackspinDrag`. O jogador regula o `BackspinDrag` com a roda do mouse. Pouco hop-up e a BB cai cedo, demais e ela sobe.

**Cadência.** `disparos/s = RPM / (60 · N)`, onde N é o número de rotações do motor por disparo. Nas armas sem motor (pump, gás e ferrolho) o RPM é o ritmo do mecanismo e N = 1, assim a mesma fórmula vale para todas.

**Munição.** Um disparo gasta exatamente uma unidade do carregador. Na espingarda a unidade é o cartucho, que solta 3 esferas dividindo a energia. Cada carregador guarda a própria contagem e a massa das suas BBs. Na recarga o carregador usado volta para a bolsa com o que sobrou, nada é jogado fora. Munição de outro tipo é recusada e o jogo mostra o motivo.

**Tamanho visual x tamanho físico.** A malha da BB é desenhada maior do que ela é para dar para enxergar, mas a física usa o raio real. Nenhum valor físico é tirado do tamanho do modelo.

**Física a 120 Hz com colisão contínua.** Uma BB a 120 m/s anda 1 metro por tick e tem 6 mm de diâmetro. Sem detecção contínua de colisão ela atravessaria os alvos.

**Cada estado mora no sistema responsável por ele.** O carregador é dono da munição e da massa da BB. A arma é dona da energia, do RPM, do modo de tiro e do hop-up. A BB é dona da própria física depois do disparo. O HUD só desenha o que recebe por sinais.

**Inimigos.** Cada kiwi é uma máquina de estados (calmo, desconfiado, chamando no rádio, caçando, fugindo para a sirene, caído) com componentes separados para visão, voz, corpo e arma. A visão é um cone com alcance que depende da postura do jogador: em pé ele é visto de mais longe do que agachado ou deitado. O caminho dos inimigos usa uma malha de navegação gerada quando a fase carrega.

**Jogo em dupla.** O jogo sempre roda como servidor, mesmo sozinho, então existe um caminho de código só. Pela rede passam a posição, a rotação, a cabeça e a arma em mãos de cada jogador. O servidor decide tudo que muda o mundo: inimigos, alarme, objetivos e dano.

## Trabalho final - geração procedural na partida

Vídeo de uma partida do começo ao fim: https://youtu.be/xry2Bkpc-2Q

GDD: [docs/GDD-Kiwi-Empire.pdf](docs/GDD-Kiwi-Empire.pdf)

O jogo é o mesmo das atividades anteriores, e o GDD entregue antes da implementação descreve o que mudou: cada partida de uma missão tem uma **seed**, e a seed decide onde estão a maleta, a saída e os suprimentos, e como sopra o vento. O jogador não pode decorar a missão: precisa observar a base com o binóculo antes de entrar e corrigir os tiros longos pelo vento.

### Uma partida

1. No menu, **PLAY** leva ao esconderijo. No quadro de missões, escolha a missão e aperte **DEPLOY**.
2. O briefing conta a missão enquanto a fase carrega e mostra no topo a seed da partida, o vento máximo da missão e os controles principais. **Enter** começa.
3. **Objetivo:** achar o item (ele tem uma luz própria), pegá-lo segurando **E** até o anel fechar e chegar à saída, que só aparece como marcador depois que o item foi pego. O objetivo fica no canto da tela e o vento no topo.
4. **Vitória:** chegar à saída com o item. O boletim mostra a nota, os pontos e a seed, e o jogo volta ao esconderijo com a próxima missão liberada. Concluir as três missões mostra o fim da campanha com a nota de cada uma.
5. **Derrota:** ficar sem vida. O boletim diz que a missão falhou e como tentar de novo: o quadro abre na mesma missão e a nova tentativa usa a mesma seed, para que o que o jogador aprendeu daquela disposição valha. Depois de uma vitória, a próxima partida sorteia outra seed.

Todas as teclas estão em **Esc > OPTIONS > CONTROLS**.

### Os dois conceitos de geração procedural

**Itens por mapa de densidade, com chave e persistência.** Cada missão tem pontos candidatos para o item, para a saída e para caixas de suprimento (`Marker3D` nos grupos `spot_item`, `spot_exfil` e `spot_supply`). No início da partida, um ruído fBm (a mesma classe `TerrainNoise` da Atividade 3, escala 0,045, 3 oitavas) com a seed da partida é amostrado na posição de cada candidato: o item vai para o candidato de maior densidade do seu grupo, a saída também, e uma caixa de suprimento aparece em cada candidato cuja densidade passa de 0 (mais ou menos metade deles), com um tipo de carregador sorteado pela seed. Cada caixa tem a chave `seed:missão:supply:índice`. Pegar uma caixa guarda a chave, e enquanto a seed for a mesma (reiniciar ou tentar de novo depois de perder) a caixa não volta. Uma seed nova esquece o que foi pego. O código está em `Components/seeded_placement.gd`.

**Ruído no tempo: o vento.** O autoload `Wind` lê a direção e as rajadas de um ruído Perlin amostrado ao longo do relógio da missão, com a seed da partida: a direção passeia em torno de uma direção base e a força varia entre 35% e 100% do vento máximo da missão (1,2, 1,8 e 2,4 m/s nas três missões). O vento entra na física de cada BB como arrasto contra o ar em movimento: `ar = velocidade - vento`, e o arrasto é calculado com essa velocidade relativa. Com 3 m/s de vento lateral e 1,49 J, uma BB de 0,20 g desvia 0,55 m em 26 m e uma de 0,40 g desvia 0,29 m, por isso BBs mais pesadas passam a valer a compra. O indicador no topo da tela mostra para onde o vento sopra em relação a onde o jogador olha. O esconderijo e o estande de tiro não têm vento.

Os dois saem de uma única seed, e em dupla os dois computadores calculam a disposição e o vento a partir dela: só a seed passa pela rede.

### Mapa impossível

Depois do sorteio, o jogo confere cada escolha na malha de navegação que a fase gera: os polígonos são agrupados em ilhas pelos vértices que compartilham, e o item e a saída precisam estar na mesma ilha em que o jogador começa, com pelo menos 18 m entre os dois. Se a seed falha, ela é incrementada e o sorteio é refeito, até 24 vezes, e a seed que passa é a mostrada ao jogador. A malha de navegação é feita para os kiwis e é mais restrita que o jogador: nas casas de piso elevado das missões 1 e 2 ela não entra, então o lugar original do item, que foi colocado à mão pelo level designer, é marcado como confiável e não passa por essa verificação.

### Diferenças em relação ao GDD

- **Os pontos candidatos não foram colocados à mão, um a um.** Uma ferramenta gera a malha de navegação de cada fase, fica só com o que é alcançável a partir do início, e escolhe pontos espalhados e com espaço livre em volta. O lugar original do item e da saída de cada fase continua sendo um dos candidatos. Motivo: garantir que todo candidato seja alcançável antes mesmo da verificação de mapa impossível.
- **Progressão da dificuldade procedural:** o GDD dizia que as missões mais avançadas teriam vento mais forte e mais variável e mais lugares para o item. O vento máximo cresce de missão para missão, mas a variação e o número de lugares são parecidos nas três (6 lugares para o item nas missões 1 e 2, 5 na terceira). Motivo: tempo; a terceira missão já é a maior.
- **Tentar de novo depois de perder** não é um botão na tela de derrota: o boletim diz como fazer, e o quadro de missões abre na missão perdida, com a mesma seed. Motivo: a derrota já voltava ao esconderijo, e o quadro é o único lugar de onde se entra numa missão.
- **O briefing mostra também os controles principais**, além da seed e do vento. Motivo: o estado "início da partida" pede que o jogador saiba os controles.
- **Do escopo desejável**, entrou a build para Linux. Não entraram o campo para digitar uma seed, os postos e rotas dos kiwis sorteados pela seed, bandeiras e vegetação com vento, o tremor da mira, a missão extra no mundo da Atividade 3 e o salvar no meio da missão.

## Atividade 3 - Mundo procedural

No menu, **PROCEDURAL WORLD** abre um mundo gerado por código, sem missões e sem inimigos: o terreno nasce em pedaços em volta do jogador, tem uma caverna, itens para coletar, inventário e salvar e carregar. O jogador e o HUD são os mesmos do jogo de airsoft. A cena é `World/procedural_world.tscn` e todos os parâmetros ficam no recurso `World/world_settings.tres`, editável no Inspector.

### Controles do mundo procedural

| Tecla | Ação |
|---|---|
| E | Pegar um item |
| I | Abrir e fechar o inventário |
| F5 / F9 | Salvar / carregar |
| F3 | Informações de depuração (posição verdadeira, chunk, origem, chunks carregados) |
| F4 | Pintar cada chunk de uma cor, para ver as bordas |
| F6 | Vista de cima, mostrando a grade 3x3 seguindo o jogador |
| F7 | Andar rápido, para chegar longe e ver o floating origin |
| F8 | Ligar e desligar o floating origin |

### Decisões de modelagem

**Ruído e parâmetros.** Perlin (`FastNoiseLite`, sem o fractal dele) com o fBm escrito por nós: 5 oitavas, persistência 0,5, lacunaridade 2, escala 0,006 (colinas de uns 170 m) e semente 7. O resultado vai de 0 a 1 e passa por uma curva de altura (recurso `Curve`) que achata as baixadas e levanta os picos, e depois é multiplicado pela altura máxima de 70 m. Mudar qualquer parâmetro e regenerar dá outro terreno, e não mudar nenhum dá o mesmo.

**Faixas de altura.** Cinco faixas pela altura depois da curva: água (até 0,30), areia (até 0,34), campo (até 0,58), rocha (até 0,82) e neve. Cada faixa tem textura, cor e diz se é caminhável. A água não é: uma segunda colisão, que só o jogador enxerga, sobe 4 m acima da água e vira uma parede invisível na margem. Os tiros passam por ela.

**Chunks.** Cada chunk tem 64 x 64 quadrados (65 x 65 vértices) com 2 m entre vértices, ou seja, 128 m de lado, e é uma malha própria (`ArrayMesh`) com colisão `HeightMapShape3D`. Sempre há 9 chunks carregados: o do jogador e os 8 vizinhos. O ruído é amostrado na coordenada global (`cx * 128 + x`), e as normais são calculadas com um vértice a mais de cada lado, também na coordenada global, então não aparece degrau nem emenda de sombra entre chunks. Os chunks são gerados em threads (`WorkerThreadPool`) e os que saem da grade voltam para um pool e são reaproveitados.

**Chave dos itens.** Os itens nascem numa grade global de 8 em 8 m, com um deslocamento pequeno e fixo em cada ponto, onde um segundo ruído (fBm de 3 oitavas, escala 0,03, offset 1000) passa de 0,32, e só em faixa caminhável, pousados na altura do terreno. O próprio valor do ruído escolhe o tipo: perto do limiar é carregador de fuzil (comum) e quanto mais alto, pistola, cartuchos e por fim granada (rara). A chave é `semente:cx:cz:i`, onde `i` conta todos os candidatos que passam no teste, inclusive os já coletados, então coletar um item não muda a chave dos outros. Ao gerar um chunk, itens com a chave no conjunto de coletados não são criados.

**Floating origin.** Quando o jogador passa de 512 m da origem da cena (configurável), tudo que está na raiz da cena é deslocado de volta por um número inteiro de chunks: o jogador, as BBs no ar e os efeitos, e os chunks são reposicionados pela coordenada deles. O deslocamento acumulado fica guardado, e a posição verdadeira é a posição na cena mais esse deslocamento. É ela que entra no ruído, na conta do chunk, na chave dos itens e no save. O deslocamento acontece no passo de física, então a velocidade continua a mesma, inclusive no meio de um pulo.

**Caverna.** Autômato celular numa grade de 24 x 24 células de 2 m. A grade começa com 47% de paredes sorteadas com uma semente derivada da semente do mundo e da coordenada do chunk, com a borda sempre parede. Depois vêm 5 passos da regra de vizinhança de Moore (mais de 4 paredes em volta vira parede, menos de 4 vira chão, exatamente 4 fica como está). Um flood fill encontra as salas, as menores que 14 células são fechadas, túneis ligam as salas que sobraram até ficar uma só, e a entrada é aberta no lado da borda mais perto da sala principal. A grade vira um bloco de rocha: chão, paredes de 4,5 m, teto e um topo irregular, com o terreno aplainado embaixo dela. Um em cada 4 chunks pode ter caverna, se o terreno ali for seco e não variar mais de 22 m. Dentro dela há cristais para coletar e luzes. O jogador começa perto da entrada da caverna mais próxima.

A caverna fica num bloco de rocha sobre o terreno, e não embaixo dele, porque o terreno de cada chunk é um mapa de altura: para entrar por baixo seria preciso furar a malha e a colisão. O terreno é aplainado só dentro do próprio chunk, então a borda com os vizinhos continua sem degrau. Caverna sem entrada ou sem saída não acontece: a entrada é aberta depois que as salas viram uma só e vai até ela, então todo o chão é alcançável a partir de fora. Uma grade que terminasse sem nenhum chão não ganharia porta, e o chunk ficaria sem caverna.

**Inventário.** A classe `Inventory` é só dados: uma lista de slots com o id do item e a quantidade, 8 slots e uma pilha máxima por tipo. Quando muda, ela emite o sinal `changed`, e o HUD (a contagem no canto) e a tela do inventário escutam esse sinal. Se não cabe, a coleta falha com aviso e o item fica no chão.

**Salvar e carregar.** O save fica em `user://world_save.json` e guarda a semente, os parâmetros do ruído, as chaves coletadas, o inventário e a posição verdadeira do jogador. Carregar descarta os chunks, reconstrói o mundo daquela semente e põe o jogador no lugar, sem os itens já coletados.

## Organização do projeto

| Pasta | Conteúdo |
|---|---|
| `Autoload/` | Sistemas globais: missão e pontuação, alarme, esquadrão, bancada, som, rede, configurações |
| `Player/` | Jogador e seus componentes |
| `Guns/` | Armas, carregadores e BBs |
| `Characters/Enemy/` | Inimigos |
| `Components/` | Peças reutilizáveis (objetivos, interação, visão, navegação) |
| `Levels/` | Fases, esconderijo e terrenos |
| `World/` | Mundo procedural: ruído, chunks, caverna, itens, inventário e save |
| `docs/` | GDD do trabalho final |
| `HUD/` e `UI/` | Interface do jogo, menus, quadro de missões e briefing |
| `Models/`, `Textures/`, `Sounds/`, `Fonts/`, `Shaders/` | Assets |
