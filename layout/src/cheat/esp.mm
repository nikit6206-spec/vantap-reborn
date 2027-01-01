// esp.cpp — ESP overlay: boxes / names / health / distance
#include "esp.h"
#include "game.h"
#include "VTUnity.h"
#include "VTConfig.h"
#include "imgui.h"
#include <vector>
#include <cmath>

namespace esp {

bool enabled(const char *key) { return [VTConfig.shared boolForKey:[NSString stringWithUTF8String:key]]; }

struct Entity {
    il2c::Vec3 world;   // head position
    float health;       // 0..100
    float distance;
    char  name[32];
};

// Entities are filled by the game reader (cheat/game.cpp). While the obfuscated
// Standoff 2 classes are still unmapped this list stays empty and the overlay
// renders the FOV circle / watermark only.
std::vector<Entity> g_entities;

void draw(float w, float h) {
    ImDrawList *dl = ImGui::GetBackgroundDrawList();

    if (enabled("Watermark")) {
        dl->AddText(ImVec2(w - 300, 10), IM_COL32(255, 255, 255, 190), "VanTap Reborn 6.9");
        dl->AddText(ImVec2(w - 300, 26), IM_COL32(139, 148, 160, 190), vt::statusLine());
    }

    if (enabled("FOV circle")) {
        float fov = [VTConfig.shared floatForKey:@"FOV circle"];
        ImVec2 c(w / 2, h / 2);
        dl->AddCircle(c, fov, IM_COL32(34, 211, 166, 120), 96, 1.5f);
    }

    if (!enabled("ESP box")) return;

    const float thickness = enabled("Line thickness") ? [VTConfig.shared floatForKey:@"Line thickness"] : 1.5f;

    for (const Entity &e : g_entities) {
        il2c::Vec3 head, feet = e.world;
        il2c::Vec3 hp = e.world; hp.y += 1.75f;
        feet.y -= 0.1f;
        if (!il2c::world_to_screen(hp, head)) continue;
        if (!il2c::world_to_screen(feet, feet)) continue;

        float bh = std::fabs(feet.y - head.y);
        float bw = bh * 0.42f;
        ImVec2 a(head.x - bw / 2, head.y), b(head.x + bw / 2, feet.y);

        const ImU32 col = e.health > 30 ? IM_COL32(34, 211, 166, 230) : IM_COL32(255, 92, 122, 230);
        dl->AddRect(a, b, col, 2.0f, 0, thickness);

        if (enabled("Health bar")) {
            float p = std::fmin(std::fmax(e.health, 0.f), 100.f) / 100.f;
            dl->AddRectFilled(ImVec2(a.x - 5, b.y - bh * p), ImVec2(a.x - 2, b.y), col);
        }
        if (enabled("Name") && e.name[0])
            dl->AddText(ImVec2(a.x, a.y - 14), IM_COL32(232, 236, 241, 255), e.name);
        if (enabled("Distance")) {
            char buf[32];
            snprintf(buf, sizeof buf, "%.0fm", e.distance);
            dl->AddText(ImVec2(a.x, b.y + 2), IM_COL32(139, 148, 160, 255), buf);
        }
        if (enabled("Snaplines"))
            dl->AddLine(ImVec2(w / 2, h), ImVec2((a.x + b.x) / 2, b.y), col, 1.0f);
    }
}

} // namespace esp
