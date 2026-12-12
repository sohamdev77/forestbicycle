# FOREST RIDE BY SOHAM

A complete, first-person (FPP) 3D forest bicycle racing game for Android built with **Godot 4** and **GDScript**.

**Developer:** Soham Das  
**GitHub:** [sohamdev77/forestbicycle](https://github.com/sohamdev77/forestbicycle)  
**Instagram:** [@developersohamm](https://www.instagram.com/developersohamm/)  
**LinkedIn:** [@sohamdev77](https://www.linkedin.com/in/sohamdev77/)

---

## Core Features

- **Pure First-Person Perspective (FPP):** Natural seated rider camera looking over the real `cycle.glb` handlebar, grips, brake levers, stem, front fork, and front tyre, with cadence bobbing, rough-terrain vibration, cornering lean/look-ahead, braking weight-transfer dip, collision shake, and speed-sensitive FOV.
- **Procedural Articulated Hands & Forearms:** Five-finger hands (thumb + 4 articulated fingers) and forearms anchored directly to the handlebar grips—turning with the steering pivot, curling onto brake levers during braking, and reacting to terrain vibration.
- **Custom Bicycle Physics:** Pedalling acceleration, natural coasting, slope gravity, surface-dependent rolling resistance (dirt, gravel, cobblestone, grass), aerodynamic drag, progressive front/rear braking, speed-sensitive steering, bicycle lean, and spring-damper suspension.
- **Fast Pedal Booster:** Animated glowing road booster strips with chevron shaders, particle streaks, 5-second temporary max-speed and acceleration surge, per-booster cooldowns, and dedicated HUD meter.
- **455 m Winding Forest Trail:** Built from `forest.glb` with mobile-optimized selective collision meshes (road/ground/rocks/fences only, excluding dense foliage), 42 object-pooled collectible gold coins, 5 sequential checkpoints, and a finish arch.
- **Day & Night Modes:** Real lighting, sky, shadows, and atmospheric fog transitions—including a handlebar-mounted bicycle headlight and subtle cockpit fill light in Night Mode.
- **Dynamic Audio System:** 23 synthesized OGG audio assets covering chain drive, pedal strokes, freewheel ratcheting, surface-reactive tyre rolling, brake lever clicks and friction, frame rattle, suspension thuds, speed-scaled wind, birds, insects, leaves, coin chimes, booster SFX, race cues, and adventure music, with independent bus sliders and mute control.
- **Mobile Multitouch HUD & Graphics Settings:** Responsive 16:9 landscape multitouch steering + pedal/brake controls, speedometer, race progress bar, Graphics presets (Low / Medium / High / Ultra), Shadow quality, Anti-Aliasing, Render Distance, Fog quality, Texture quality, Camera Sensitivity, Motion Effects, Target FPS, and local `ConfigFile` persistence.

---

## Project Structure

```text
res://
  assets/
    models/
      forest.glb
      cycle.glb
    ui/
      loading.png
      app_icon.png
    audio/
      bicycle/
      environment/
      coins/
      boosters/
      race/
      music/
  scenes/
    main/
      loading_screen.tscn
      main_menu.tscn
    gameplay/
      race_scene.tscn
  scripts/
    player/
      bicycle_controller.gd
      bicycle_physics.gd
      bicycle_camera.gd
      hand_controller.gd
      pedal_controller.gd
    gameplay/
      coin_manager.gd
      booster_manager.gd
      race_manager.gd
      checkpoint_manager.gd
    audio/
      audio_manager.gd
    environment/
      day_night_manager.gd
      forest_track.gd
    ui/
      loading_screen.gd
      main_menu.gd
      game_hud.gd
      settings_panel.gd
      settings_manager.gd
    systems/
      save_manager.gd
  project.godot
  default_bus_layout.tres
  export_presets.cfg
```

---

## Building the Android APK

1. Install **Godot 4.8** (with Mobile renderer) and the matching **Android Export Templates**.
2. Configure Android SDK (`platforms;android-34`, `build-tools;36.1.0`), OpenJDK 17, and your debug/release keystore in Godot Editor Settings (`Export -> Android`).
3. Import project assets:
   ```bash
   godot4 --headless --path . --import --quit
   ```
4. Export the APK:
   ```bash
   mkdir -p builds
   godot4 --headless --path . --export-debug "Android" builds/ForestRideBySoham.apk
   ```
   Or export a release build and sign it with `apksigner` using your release keystore.

---

## Controls

- **Mobile Touch (Landscape 16:9):**
  - Bottom-left `◀` / `▶`: Steer left / right (supports multitouch simultaneously with Pedal or Brake)
  - Bottom-right `PEDAL`: Hold to accelerate / pedal
  - Bottom-right `BRAKE`: Hold to apply front & rear brakes
  - Top-right `CAM` / `PAUSE`: Quick camera sensitivity & pause/settings menu
- **Desktop Keyboard:** `W` / `Up` (Pedal), `S` / `Down` / `Space` (Brake), `A` / `Left` & `D` / `Right` (Steer), `Esc` / `P` (Pause)

---

## Screenshots

| Main Menu | First-Person Riding (Day) |
|---|---|
| ![Main Menu](screenshots/main_menu.png) | ![FPP Riding](screenshots/fpp_day_riding.png) |

| Steering & Braking | Fast Pedal Booster (Night Mode) |
|---|---|
| ![Steering and Braking](screenshots/fpp_steer_brake.png) | ![Night Headlight & Boost](screenshots/fpp_night_headlight.png) |

| Android 34 Emulator (Mobile Vulkan) |
|---|
| ![Android FPP](screenshots/android_emulator_fpp.png) |

---

## Third-Party Assets & Licences

- `assets/models/forest.glb` and `assets/models/cycle.glb`: Supplied 3D environment and bicycle assets; original meshes, materials, and embedded textures are preserved in-project.
- All audio files in `assets/audio/` are original procedurally synthesized OGG Vorbis assets created for this project.

