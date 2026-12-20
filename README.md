# Assetto Corsa on Linux — Bazzite KDE

![Platform](https://img.shields.io/badge/Linux-Bazzite%20KDE-5369bd)
![Runtime](https://img.shields.io/badge/Proton-GE--Proton11--16-6942a5)
![Status](https://img.shields.io/badge/status-desktop%20validated%20%7C%20VR%20pending-yellow)

> Guia técnico e diário de engenharia de uma instalação independente do **Assetto Corsa original** (Steam App ID 244210) no Bazzite KDE, com Custom Shaders Patch, Pure, volante Logitech e preparação para VR. Não é uma distribuição do jogo ou de seus mods.

**Última revisão documental:** 20 de dezembro de 2026.  
**English summary:** A reproducible troubleshooting record for Assetto Corsa on Bazzite KDE, including a native Linux filesystem installation, Proton/.NET launcher recovery, CSP symbol resolution, Pure weather setup, wheel input and resource validation. Desktop gameplay was verified; VR, alternative launchers and performance automation remain work in progress.

## Sumário

- [Estado atual](#estado-atual)
- [Ambiente de referência](#ambiente-de-referência)
- [Arquitetura de armazenamento](#arquitetura-de-armazenamento)
- [Guia de instalação e recuperação](#guia-de-instalação-e-recuperação)
- [Performance Lab](#performance-lab)
- [Histórico técnico](#histórico-técnico)
- [Diagnóstico e segurança](#diagnóstico-e-segurança)
- [Roadmap](#roadmap)
- [Referências e licenças](#referências-e-licenças)

## Estado atual

| Componente | Estado no ambiente de referência |
|---|---|
| Assetto Corsa e launcher original Steam | ✅ Abrem e permitem jogar |
| Instalação Linux independente em Btrfs | ✅ Consolidada; seleção Linux confirmada |
| Isolamento da instalação Windows | ✅ Configurado; persistência pós-reboot ainda a validar |
| GE-Proton11-16 e .NET 4.8 | ✅ Launcher recuperado |
| CSP 0.3.2-preview2 (build 4305) | ✅ Carregado; carros e pistas testados |
| Pure 3.59 LCS | ✅ Script meteorológico ativo |
| Rain FX, asfalto molhado, poças e reflexos | ✅ Observados em jogo após instalação de recursos |
| Física de chuva e áudio de trovões | ⏳ Validação específica pendente |
| Logitech G923 e câmbio FreeJoy JACK-SQ | ✅ Mapeados pelo launcher original |
| TrueForce sintetizado (LogiWheel) | 🧪 Ajuste geral em tempo real testado; desenvolvimento separado |
| CM-RS / ProLauncher | ⏳ Integração com runtime atual pendente |
| TrueForce no Gaming Mode / G923 | ✅ Funcionamento confirmado com AC15B no ambiente de referência |
| Gamescope / navegação por controle | ⏳ Navegação e proteção de tela ainda não validadas |
| Pico 4 / VR | ⏳ Não validado neste jogo |
| AC Performance Lab | 🧪 Uma captura real salva; métricas e automação incompletas |

Os estados acima representam evidências de uma configuração específica, não certificação de compatibilidade universal. Versões posteriores de Proton, CSP, Pure e do kernel podem exigir outros procedimentos.

## Ambiente de referência

| Item | Configuração |
|---|---|
| Sistema | Bazzite KDE (Fedora 45), Wayland |
| Kernel registrado | 7.3.4-ogc8.1.fc45.x86_64 |
| CPU / GPU | Ryzen 7 5700X3D / Radeon RX 7800 XT |
| Runtime | GE-Proton11-16-x86_64; Steam Linux Runtime 4 |
| Armazenamento | Btrfs para Linux; NTFS para Windows em SSD separado |
| Volante | Logitech G923 PlayStation/PC (046d:c266) |
| Câmbio | FreeJoy JACK-SQ (8587:5757) |
| VR pretendido | Pico 4; investigar WiVRn/OpenXR e Virtual Desktop conforme compatibilidade |

## Arquitetura de armazenamento

A abordagem inicial compartilhava carros e pistas do Windows por uma camada inferior somente leitura com OverlayFS e uma camada de escrita Linux. O conceito funcionou nos testes de montagem, mas a complexidade de integração e um problema com arquivos NTFS comprimidos motivaram a mudança.

**Decisão final:** somente o Assetto Corsa fica integralmente em Btrfs, sem compartilhamento de conteúdo, prefixo ou configuração com a instalação Windows. Os demais jogos da biblioteca Steam em NTFS continuam disponíveis.

```mermaid
flowchart LR
    S[Steam no Bazzite] --> L[Assetto Corsa Linux / Btrfs]
    L --> C[Carros, pistas, CSP e Pure locais]
    L --> P[Prefixo Proton 244210]
    W[SSD Windows / NTFS] --> O[Outros jogos Steam]
    W --> A[Assetto Corsa Windows]
    A -. ocultação seletiva no Linux .-> I[Isolamento apenas App 244210]
```

Na migração AC10A, 69.608 arquivos de carros e pistas (172.291.407.189 bytes, aproximadamente 160,46 GiB) foram copiados e verificados. AC10B consolidou o conteúdo diretamente em `content/cars` e `content/tracks` e removeu as montagens OverlayFS antigas. A instalação Windows permaneceu preservada; montagens bind somente leitura ocultam especificamente seu manifesto e diretório do jogo durante o uso do Linux. Não se recomenda reproduzir essas montagens cegamente em outra máquina: os caminhos e as unidades systemd dependem do ambiente.

### Estrutura lógica

```text
~/.local/share/Steam/steamapps/
├── appmanifest_244210.acf
├── common/assettocorsa/
│   ├── acs.exe
│   ├── content/{cars,tracks}/
│   ├── extension/
│   ├── system/cfg/ppfilters/
│   └── apps/
└── compatdata/244210/pfx/
    └── drive_c/users/steamuser/Documents/Assetto Corsa/
        ├── cfg/
        └── logs/

~/Projetos/AssettoCorsa-Linux/
├── Scripts/
├── Backups/
├── Launchers/
├── CSP-Resources/
└── PerformanceLab/
```

Os caminhos são exemplos do ambiente registrado. Em outras bibliotecas Steam, localize a instalação e o prefixo efetivamente usados.

## Guia de instalação e recuperação

### 1. Jogo base e Proton

1. Adquira/instale o Assetto Corsa original pela Steam em uma biblioteca Linux nativa (preferencialmente Btrfs ou ext4).
2. Use um prefixo dedicado ao App ID 244210. Faça backup antes de qualquer migração.
3. Configure GE-Proton11-16 na compatibilidade do jogo. O GE deve ser obtido de fonte oficial.
4. Teste o launcher e uma corrida com o jogo base antes de acrescentar CSP/Pure.
5. Valide com um carro e pista originais; só então teste mods.

No histórico deste projeto, a primeira inicialização falhou mesmo com o prefixo criado e shaders baixados. Erros Wine de HID, RPC e serviços apareceram no log, mas a simples presença desses avisos não identificava a causa raiz.

### 2. Recuperação do launcher original: .NET 4.8

O launcher original depende de .NET. A instalação de .NET Framework 4.8 pelo mecanismo Protonfixes foi confirmada pelo valor de registro Release 528049.

O problema persistente foi uma colisão de nomes no prefixo Wine:

- `windows/Microsoft.NET`: instalação nativa de .NET.
- `windows/microsoft.net`: diretório legado de stubs do Wine.

Em Btrfs sensível a maiúsculas/minúsculas, ambos coexistiam. O launcher apresentava `System.IO.FileNotFoundException` e falhas de resolução de assemblies/GAC. A etapa AC10U moveu o diretório legado para um backup, sem apagar a instalação nativa, e confirmou 241 entradas de GAC. O launcher voltou a abrir e o usuário configurou volante e câmbio e entrou em corrida.

Durante essa recuperação, `PROTON_USE_XALIA=0` foi condicionado especificamente ao App ID 244210. O override `mscoree=native` foi preservado. Não aplique essas alterações a todos os jogos nem remova diretórios .NET sem verificar sua identidade e conteúdo. Esta correção é histórica, não um procedimento universal de instalação.

### 3. Custom Shaders Patch

Versão testada: **0.3.2-preview2, build 4305**. Instale os arquivos do pacote legítimo do CSP na raiz Linux do jogo, seguindo as instruções da versão correspondente. O diretório `extension` e o carregador `dwrite.dll` devem estar na instalação correta.

Um bloqueio importante foi a resolução de símbolos de `acs.exe`. O proxy `dbghelp.dll` do projeto [ac-csp-wine-dbghelp](https://github.com/Joakoali/ac-csp-wine-dbghelp) foi preparado com o `dbghelp` x64 do GE-Proton11-16, preservado como `dbghelp_real.dll`, e com `acs_publics.txt` gerado a partir do PDB correspondente. O diagnóstico confirmou:

```text
All 1558 functions were found successfully
```

No prefixo testado, overrides nativo/builtin de `dwrite`, `dbghelp` e `dbghelp_real` foram associados ao executável do simulador. Exemplo do valor empregado na integração:

```text
WINEDLLOVERRIDES=dwrite=n,b;dbghelp=n,b;dbghelp_real=n,b
```

Não reutilize DLLs ou listas de símbolos de outra build sem conferir arquitetura e compatibilidade. Não estão incluídos aqui binários ou pacotes CSP.

### 4. Pure

Versão testada: **Pure 3.59**. Foram identificadas as implementações Pure LCS e Gamma e os controladores `pureCtrl static` e `pureCtrl`. O problema “no Pure weather script running” ocorreu com configurações divergentes entre o jogo e o perfil de usuário.

AC12B alinhou a seção `[BASIC]` de `weather_fx.ini` da instalação e do perfil de usuário:

```ini
[BASIC]
ENABLED=1
IMPLEMENTATION=Pure LCS
CONTROLLER=pureCtrl static
```

Verificações adicionais:

- `extension/weather/Pure LCS/manifest.ini`, `weather.lua` e controlador correspondente.
- Filtro de pós-processamento `pure` e `POST_PROCESS ENABLED=1` em `video.ini`.
- Apps PureConfig, PurePP e PurePlanner.
- Logs do CSP indicando carregamento do script meteorológico, controlador e bancos de áudio de chuva.

O Pure Planner permite alterar o clima durante a sessão. A condição inicial selecionada no launcher não necessariamente coincide com a condição posteriormente escolhida no app.

### 5. Rain FX, configurações de carros/pistas e VAO

Inicialmente havia chuva no para-brisa e raios, mas asfalto aparentemente seco, ausência de poças e problemas de iluminação no cockpit. Rain FX já estava habilitado e o log de Monza já registrava meshes de poças. Portanto, não bastava repetir a instalação do Pure.

AC12G catalogou recursos dos repositórios públicos do CSP:

| Repositório | Commit registrado |
|---|---|
| [acc-extension-config](https://github.com/ac-custom-shaders-patch/acc-extension-config) | `2b786743f0009ca9f87c38daa309f47e4f7c8c24` |
| [acc-extension-extra-vao](https://github.com/ac-custom-shaders-patch/acc-extension-extra-vao) | `84ad17daa5c8c66708393ae8aecd5347f7590955` |
| [acc-extension-cars-vao](https://github.com/ac-custom-shaders-patch/acc-extension-cars-vao) | `2b7d54e14f86b6759d9b48503372607c7db849a0` |

O instalador registrou 1.490 recursos novos, 90 preservados, 2.428.430.538 bytes adicionados e zero falhas. Foram contemplados `config/cars`, `config/tracks`, `vao-patches` e `vao-patches-cars`.

Após essa etapa, o teste real confirmou asfalto molhado, poças, reflexos e correção visual do cockpit. A associação temporal é evidência útil, mas não isola qual arquivo resolveu cada problema. A física de pista molhada ainda deve ser comparada em condições controladas.

### 6. Volante, câmbio e integração do LogiWheel

O launcher original reconheceu G923 e JACK-SQ e permitiu mapeá-los. Os índices DirectInput (`JOY`) dependem da ordem de enumeração: não copie os valores de outra máquina.

O perfil validado utilizou `INPUT_METHOD=WHEEL`. O volante foi configurado a 900 graus, com eixos de direção e três pedais; o câmbio recebeu sete posições incluindo ré. Ajustes Linux de precisão evdev/joydev removeram a zona morta observada, com regras dedicadas ao G923.

O driver `hid-logitech-dd` v0.43.1 e o LogiWheel foram integrados posteriormente. Um supervisor de sessão resolve a retenção do relay após o fechamento do simulador, sem confundir o retorno ao launcher com o encerramento do jogo. A documentação do mixer e seu desenvolvimento ficam em [Rotary-s-Trueforce-mixer](https://github.com/RotaryMaster/Rotary-s-Trueforce-mixer).

### 7. AC15B: TrueForce no Gaming Mode

**Validado pelo mantenedor em 20/12/2026** no ambiente de referência: o TrueForce voltou a funcionar com o G923 no Gaming Mode da Steam. A validação física é um relato de teste, não uma matriz de compatibilidade. Proteção de tela, VR e navegação por controle continuam pendentes.

A captura AC15A viu o G923 acessível e o simulador escutando, mas o `logi-launch` deixou o jogo sem identificação e pulou o relay. O AC15B normaliza o PATH e o App ID apenas no lançamento do Assetto Corsa original em Gamescope, valida o plano de FFB nativo e usa o relay já presente no prefixo. Não substitui o driver, o supervisor, o Proton nem arquivos da instalação Windows.

**Pré-requisitos:** a estrutura local descrita acima, o supervisor `Scripts/ac-session-supervisor.py`, LogiWheel e `logi-launch` instalados e o relay no prefixo Linux do App ID 244210. É uma correção para uma instalação existente, não um instalador genérico.

1. Feche o jogo, salve a linha atual das opções de inicialização da Steam e rode `bash scripts/AC15B-TrueForce-Gaming.sh` a partir deste repositório.
2. Após `AC15B_PREPARADO_TESTE_REAL_PENDENTE`, coloque **somente** a linha indicada em `OPCOES_STEAM` na entrada original do jogo. Fora do Gaming Mode, o wrapper mantém a cadeia anterior de supervisor e launcher.
3. Teste a vibração em pista e o encerramento do jogo. De volta ao KDE, execute `bash scripts/AC15B-TrueForce-Gaming.sh --relatorio` para ler o log mais recente. Em caso de pré-validação malsucedida, o jogo usa a cadeia original e o motivo fica em `Relatorios/AC15B-Gaming-*.log`.
4. Para reverter, restaure a linha salva no passo 1. No ambiente de referência anterior ao AC15B, ela corresponde à linha `ROLLBACK_OPCOES_STEAM` emitida pelo instalador.

## Performance Lab

Protótipo de app Lua do CSP com coleta amostral e histórico planejado. AC12G instalou a primeira versão. O relatório AC11N/PERF01B confirmou uma captura:

| Campo | Resultado |
|---|---|
| Cenário | Monza / Toyota Supra MKIV Drift |
| Duração | 120 s, encerramento por limite |
| Amostras | 240 |
| FPS amostrado | 444,29–591,12 |
| CPU/GPU brutos | 0 em todas as amostras; métrica não validada |
| Chuva/umidade/poças | 0; captura em condição seca |
| RainFX / WeatherFX | Ativos |
| VR | API retornou ausência |

FPS amostrado não equivale a frame times reais ou 1% low. Não usar os zeros como prova de consumo nulo. Não há comparação controlada em chuva nem benchmark VR ainda.

A próxima arquitetura separa coleta de interface, identifica versões e configurações antes da corrida, automatiza persistência/importação e oferece benchmark guiado com validação de cenário, estabilização, ocultação da interface e comparação de até dez sessões. O histórico deve ser maior que o limite de comparação. Objetivo de desempenho: medir o próprio overhead, evitar serviços residentes e minimizar gravações. Nenhum objetivo de overhead é considerado atingido sem medição.

## Histórico técnico

| Etapa | Resultado / aprendizado |
|---|---|
| AC02 | Montagem NTFS e seleção da biblioteca; OverlayFS seletivo inicialmente validado |
| AC05 | Instalações separadas CSP/Pure; problemas de inicialização e controles |
| AC10A | Cópia de conteúdo para Btrfs; arquivos NTFS comprimidos exigiram leitura sequencial em vez de cópia esparsa |
| AC10B | Consolidação Linux e isolamento específico do App ID 244210 |
| AC10C–F | Verificações de origem, ajustes de overrides; guard de lançamento depois removido |
| AC10G–U | GE-Proton11-16, .NET 4.8, colisão de diretórios corrigida; launcher e corrida confirmados |
| AC11A–I | Integração LogiWheel, preservação de controles e encerramento do relay |
| AC11L–M | App In-Game experimental, ajuste de intensidade e presets; detalhes no repositório TrueForce |
| AC12A–C | Diagnóstico e sincronização do Pure LCS; script confirmado em execução |
| AC12D–F | Rain FX, investigação de física/áudio e inspeção do SDK Lua |
| AC12G | Recursos CSP/VAO e Performance Lab Alpha 0.1 instalados |
| AC11N/PERF01B | Auditoria da captura real e identificação de limitações de telemetria/interface |
| AC15A–B | Relay do TrueForce recuperado no Gaming Mode; funcionamento confirmado no G923 |

A sequência documenta as principais etapas recuperáveis até 20/12/2026. Não representa uma cópia integral de todos os logs ou scripts históricos.

## Diagnóstico e segurança

Exemplo de auditoria somente leitura para uma biblioteca padrão:

```bash
AC="$HOME/.local/share/Steam/steamapps/common/assettocorsa"
PFX="$HOME/.local/share/Steam/steamapps/compatdata/244210/pfx"
DOC="$PFX/drive_c/users/steamuser/Documents/Assetto Corsa"
findmnt -T "$AC" -o TARGET,SOURCE,FSTYPE,OPTIONS
findmnt -T "$PFX" -o TARGET,SOURCE,FSTYPE,OPTIONS
for f in "$AC/extension/config/weather_fx.ini" "$DOC/cfg/extension/weather_fx.ini"; do
  if test -f "$f"; then printf '\n--- %s ---\n' "$f"; grep -E '^\[BASIC\]|^(ENABLED|IMPLEMENTATION|CONTROLLER)=' "$f"; fi
done
grep -iE 'Pure|RainFX|Puddle mesh|WeatherFX' "$DOC/logs/custom_shaders_patch.log" 2>/dev/null | tail -40
```

Princípios do projeto: identificar versões e causas antes de alterar; backup e rollback; fechar somente processos afetados; preservar outros jogos; não modificar a base imutável sem necessidade; evitar logs com dados pessoais; não apagar prefixos ou instalações funcionais. Os caminhos do perfil CSP podem variar: confira os arquivos realmente usados.

## Roadmap

- [x] Jogo original e launcher funcional em Btrfs.
- [x] CSP/Pure e recursos gráficos testados.
- [x] Mapeamento físico G923 e JACK-SQ.
- [ ] Validar isolamento após reboot, física de chuva e áudio meteorológico.
- [ ] Resolver CM-RS/ProLauncher no runtime atual e navegação Gamescope.
- [ ] Automatizar Performance Lab, métricas confiáveis e benchmark guiado.
- [ ] Presets gráficos por pista/car/layout/modo.
- [ ] Validar Pico 4 e medir latência/desempenho real em VR.

## Referências e licenças

- [Bazzite](https://bazzite.gg/) · [GE-Proton](https://github.com/GloriousEggroll/proton-ge-custom) · [Proton](https://github.com/ValveSoftware/Proton).
- [Assetto Corsa na Steam](https://store.steampowered.com/app/244210/Assetto_Corsa/) · [Custom Shaders Patch](https://acstuff.club/patch/) · [Pure — Peter Boese](https://www.patreon.com/peterboese).
- [Proxy dbghelp](https://github.com/Joakoali/ac-csp-wine-dbghelp) · [CSP Lua SDK](https://github.com/ac-custom-shaders-patch/acc-lua-sdk).
- [Projeto Linux TrueForce](https://github.com/mescon/logitech-trueforce-linux-driver) · [Rotary TrueForce Mixer](https://github.com/RotaryMaster/Rotary-s-Trueforce-mixer).

O arquivo [LICENSE](LICENSE) existente aplica-se ao material original deste repositório nos termos cabíveis. Assetto Corsa, Pure, CSP, mods, binários, recursos e projetos externos mantêm suas respectivas licenças e direitos. Não redistribuímos jogo, DLCs, previews pagos ou conteúdo proprietário. Este é um projeto independente, não afiliado aos fabricantes ou desenvolvedores citados.

**Escopo desta publicação:** documentação histórica e técnica e o [script AC15B](scripts/AC15B-TrueForce-Gaming.sh). Os demais instaladores locais não foram sincronizados; não há release completa.
