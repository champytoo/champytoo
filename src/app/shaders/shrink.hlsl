// Show a picture smaller. Each pixel of the window covers a small area of the picture, and every
// pixel there counts for as much of it as it takes up.

#include "light.hlsl"

cbuffer Settings : register(b0, space3) {
  float strength; // how far colors are mixed as light, and not by their numbers
};

float4 main(Place place) : SV_Target {
  float2 size = sizeOfPicture();
  float2 covered = max(fwidth(place.inPicture) * size, 0.0001);
  float2 first = place.inPicture * size - covered / 2, last = first + covered;
  float3 color = 0, light = 0;
  float all = 0;
  for (int y = int(floor(first.y)); y < int(ceil(last.y)); y++)
    for (int x = int(floor(first.x)); x < int(ceil(last.x)); x++) {
      float2 part = max(min(last, float2(x + 1, y + 1)) - max(first, float2(x, y)), 0);
      float weight = part.x * part.y;
      float3 found = colorAt(int2(x, y), size);
      color += weight * found;
      light += weight * toLight(found);
      all += weight;
    }
  return float4(lerp(color / all, toColor(light / all), strength), 1);
}
