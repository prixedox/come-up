# 7. Look and feel

**Goal:** stop looking like a debug build: a stylised look of its own (DESIGN.md: bold colours, toon/comic
shading, distinct from Schedule I), a real HUD and phone, sounds for every action.

**Done when**
- A screenshot reads as Come Up, not as Hradov '91.
- Every action has a sound and a prompt; no information lives only in the debug label.
- UI works at 1280×800 with a gamepad.

**Size:** 4–6 weeks, spread across the other milestones (do the HUD early, shading after the district).

## Tasks

### 7.1 Shading
- Toon shading: 2–3 light bands, dark outlines (inverted-hull or a screen-space edge pass), saturated palette.
- Test on cars (CityCars), people (MakeHuman skins), buildings. Engine materials are StandardMaterial3D;
  a game-wide override needs an engine hook (ask the engine session for a material factory or a
  `TexCache`-style registry for materials).
- Check cost on the Deck.

### 7.2 HUD
- Replace the `Label` in `Main._hud_text` with a scene: top-left money (dirty/clean), debt and due date;
  top-right clock and heat; bottom centre the current prompt.
- Keep the data path: HUD reads `view` (host-made), so guests see the same.

### 7.3 Phone
- Opens with Tab/Select. Apps: Messages (shark, fixer, crew, batch done), Jobs (fixer), Map, Bank.
- Messages are sim events, saved, so a reload keeps them.

### 7.4 Prompts
- Near a usable thing: "F Sell to the fence", "F Strip (garage)", "Hold E Hack". Built from the same checks
  as `Main.act` so the prompt never lies.

### 7.5 Sounds
- Engine `SoundGen`/`Sfx`/`SoundBank.register`: lockpick clicks, ratchet and clunks while stripping, cash
  counted at the fence, printer rhythm, phone buzz, shark's men's car.
- Music: engine `MusicGen` per layer mood (Hustler: sparse, tense).

### 7.6 Menus
- Main menu: new game, continue, host, join (address field), settings (engine `Settings`, `GraphicsQuality`).
- Pause menu. Save slots: one per host to start.

### 7.7 Input
- Move the "act" key to `InputBindings.register` (engine), add gamepad bindings, rebinding in settings.

## Risks
- A toon pass that fights the engine's procedural textures; prototype on one car and one building first.
