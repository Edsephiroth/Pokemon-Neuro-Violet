# Pokémon Neuro Violet — Kanto Remake (Godot 4)

Remake de Kanto construído em **Godot 4.3** com engine autônoma de criação, validação e exportação de mapas para **Web (GitHub Pages — Android & PC)**.

## Jogar agora (Android & PC)
Acesse no navegador: **https://edsephiroth.github.io/Pokemon-Neuro-Violet/**

### Controles
- **PC:** `WASD` ou `Setas` para andar • `Z` / `Espaço` / `Enter` para interagir (`A`) • `X` / `Shift` para correr (`B`)
- **Android / Touch:** D-Pad virtual à esquerda • Botão **A** (Interagir) e **B** (Correr) à direita • Toque na caixa de diálogo para avançar

## Estrutura do Projeto
- `godot_project/` — Projeto fonte em Godot 4.3 (`GL Compatibility` / WebGL2)
- `engine/` — Engine autônoma de geração de mapas (`builder.py`, `renderer.py`, `catalog.py`, `validator.py`, `godot_exporter.py`, `cli.py`)
- `maps/` — Scripts geradores dos mapas de Kanto
- `docs/` — Build HTML5 pronta para GitHub Pages
