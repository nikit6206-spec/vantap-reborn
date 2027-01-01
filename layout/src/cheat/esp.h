// esp.h — overlay drawing, called from the ImGui frame
#pragma once

namespace esp {
void draw(float width, float height);
bool enabled(const char *key);
}
