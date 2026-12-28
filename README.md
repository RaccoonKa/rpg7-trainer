<div align="center">

# RPG-7 Interactive 3D Trainer

**An interactive 3D educational application for studying the design, specifications, and step-by-step disassembly & reassembly of the RPG-7 anti-tank grenade launcher.**

[![Godot Engine](https://img.shields.io/badge/Godot-4.8-478CBF?style=for-the-badge&logo=godotengine&logoColor=white)](https://godotengine.org/)
[![Renderer](https://img.shields.io/badge/Renderer-Vulkan%20Mobile-2E7D32?style=for-the-badge&logo=vulkan&logoColor=white)](https://www.vulkan.org/)
[![GDScript](https://img.shields.io/badge/Language-GDScript-355570?style=for-the-badge&logo=godotengine&logoColor=white)](https://docs.godotengine.org/)
[![License: MIT](https://img.shields.io/badge/License-MIT-D9A520?style=for-the-badge)](LICENSE)

</div>

---

## Overview

**RPG-7 Interactive 3D Trainer** is a lightweight 3D training aid built with **Godot Engine 4.8** (Vulkan Mobile renderer, Full HD `1920×1080`). It is designed for classroom and self-study demonstrations of the **RPG-7** launcher with the **PG-7V (40 mm)** grenade, following official field manual procedures.

---

## Key Features

- **4 Guided Step-by-Step Training Modes**
  1. **Field Stripping (Partial Disassembly)** *(5 steps)* — cover removal & unloading, full trigger group (USM) detachment with pin extraction, firing pin assembly removal, and trigger housing inspection.
  2. **Complete Disassembly** *(8 steps)* — field stripping plus PG-7V warhead/motor/charge separation, USM internal disassembly, barrel clamp removal, and iron sight assembly removal.
  3. **Reassembly (After Field Stripping)** *(6 steps)* — strict reverse sequence including hammer cocking & trigger function check.
  4. **Reassembly (After Complete Disassembly)** *(8 steps)* — full reverse reassembly back to combat-ready state.
- **Exploded View Mode** — smoothly separates all major assemblies in 3D space for unobstructed inspection.
- **Technical Specifications Panel** — built-in dropdown reference table covering official RPG-7 & PG-7V (40 mm) data.
- **Active Part Highlighting & Smooth Animations** — `Tween`-driven transitions with green visual highlighting on the active component(s) at each step.
- **Constrained Orbital Camera** — smooth 360° orbit, pan, and zoom with safety limits to prevent clipping inside the model.
- **Tactical Dark UI** — clean, low-distraction dark-olive/black/crimson HUD scaled for `1920×1080` with instant fullscreen toggle (`F11`) and one-click exit.

---

## Controls

| Action | Input |
| :--- | :--- |
| Orbit camera around model | **Left Mouse Button** + drag |
| Pan camera | **Right** or **Middle Mouse Button** + drag |
| Zoom in / out | **Mouse Wheel** |
| Toggle Fullscreen / Windowed | **`F11`** |
| Exit application | **Exit** button (top-right) |

---

## Technical Specifications (RPG-7 / PG-7V)

| Parameter | Specification |
| :--- | :--- |
| Year Adopted | 1961 |
| Launcher Bore Caliber | 40 mm |
| Grenade Caliber | 70–105 mm (PG-7V: 85 mm) |
| Launcher Length | 950 mm |
| PG-7V Grenade / Assembled Round Length | 640 mm / 925 mm |
| Launcher Weight (with PGO-7 sight) | 6.3 kg |
| PG-7V Round Weight | 2.2 kg |
| Muzzle Velocity | 120 m/s |
| Maximum Flight Velocity | 300 m/s |
| Sighting Range | up to 500 m |
| Maximum Range | up to 700 m |
| Effective / Point-Blank Range | ~250 m / 330 m |
| Armor Penetration | 260–750 mm RHA (by round type) |
| Rate of Fire | 4–6 rounds/min |
| Sights | Iron sights / PGO-7 optical sight |
| Standard Combat Load | 5 rounds |

---

## Project Structure

```text
rpg7-trainer/
├── assets/
│   ├── materials/          # PBR StandardMaterial3D resources (launcher & rocket)
│   ├── models/rpg7/        # Prepared multi-part 3D model (RPG7_prepared.glb)
│   └── textures/rpg7/      # PBR texture maps (Albedo, Normal, Roughness, Metallic, AO)
├── scenes/
│   └── main.tscn           # Main 3D scene with studio lighting, camera & model
├── scripts/
│   ├── main.gd             # Scene coordinator, HUD bindings & F11 fullscreen toggle
│   ├── orbit_camera.gd     # Damped orbital camera with distance/angle bounds
│   ├── rpg7_controller.gd  # Step-by-step scenarios, Tween animations & exploded view
│   └── hud.gd              # Dropdown menus, TTX table & step progress controller
├── ui/
│   └── hud.tscn            # Tactical dark-theme HUD scene
├── project.godot           # Godot 4.8 project configuration
├── LICENSE                 # MIT License
└── README.md
```

---

## Getting Started

### Prerequisites

- **Godot Engine 4.8** (or newer 4.x release) with Vulkan support.

### Run Locally

```bash
git clone https://github.com/RaccoonKa/rpg7-trainer.git
cd rpg7-trainer
```

Open `project.godot` in **Godot Engine** and press **`F5`** to launch.

---

## Credits

- **Author:** Svetozar Kirillovich Kravchuk *(Кравчук Светозар Кириллович)*
- **Academic Advisor:** Evgeny Nikolaevich Rak *(Рак Евгений Николаевич)*

## License

This project is licensed under the **MIT License** — see the [LICENSE](LICENSE) file for details.
