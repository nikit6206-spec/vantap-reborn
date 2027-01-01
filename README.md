# VanTap Reborn

Новый HUD-чит, собранный из дампа VanTap 6.9 + IL2CPP-дампа Standoff 2 (`dump.cs`, 27 592 типа).

## Что внутри

```
layout/                 Theos-приложение (iOS, arm64)
  Info.plist            бандл com.vantap.reborn, HUD-стиль
  Makefile
  src/
    main.m
    VTAppDelegate.{h,m}   UIApplication-делегат, HUD-окно (secure, выше игр), контроллер оверлея
    VTMenuPanel.{h,m}     панель меню — структура из восстановленного SUB_245313219
                          (menuTitle/header/footer, drag по хедеру, табы, свитчи, слайдеры)
    VTRenderer.{h,m}      MTKView + Dear ImGui 1.90.x (Metal backend) — тот же путь отрисовки
    VTConfig.{h,m}        персист настроек (plist)
    cheat/
      game.h              IL2CPP API + UnityEngine bindings (Camera.main, WorldToScreenPoint)
      esp.cpp             ESP: бокс, хелтбар, имя, дистанция, снаплайн, FOV-круг, watermark
offsets/
  s2_offsets.h            UnityEngine.Camera/Transform/GameObject — поля и RVA методов
  candidates.txt          классы игры, похожие на player/entity (поиск по полям)
  index.json              полный индекс типов дампа (27 592 шт.)
tools/
  gen_offsets.py          парсер dump.cs → offsets/*
preview/
  vantap-hud-preview.html визуальный макет HUD (открыть в браузере)
```

## Соответствие восстановленному VanTap

| Восстановлено из бинаря | В проекте |
|---|---|
| `HUDMainWindow` (`_isSystemWindow/_isSecure/_shouldCreateContextAsSecure`) | `VTHUDWindow` |
| `SUB_245313219` — панель (`handleTap:`, `menuDragged:`, `menuTitle:`, `header:`, `footer:`, `Switch:boolean:forTab:`, `Slider:…:floatfield:forTab:`, `changeIndex:by:`) | `VTMenuPanel` |
| `SUB_07535734` — MTKView, `drawInMTKView:` | `VTRendererView` |
| `MetalContext` / `FramebufferDescriptor` / `MetalBuffer` | imgui Metal backend (штатный) |
| `VTConfig` — персист | plist `/var/mobile/Library/Preferences/com.vantap.reborn.plist` |

## Сборка

```
git clone --depth 1 --branch docking https://github.com/ocornut/imgui layout/third_party/imgui
cd layout && make package
```

## Что ещё не закрыто (честно)

Классы Standoff 2 обфусцированы (Axlebolt): `Player`-типа с `health`/`IsDead` не существует —
их надо искать вручную по `offsets/candidates.txt` + `index.json`. Пока маппинг не сделан,
`esp::g_entities` пуст: работает HUD-меню, FOV-круг и watermark; ESP-модуль готов к заполнению.
