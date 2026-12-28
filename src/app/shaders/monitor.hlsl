// The look of a monitor of 1997, on the game's own pixels.
//
// All is counted as light. The lines and the phosphors only move light from one pixel of the window
// to the next, so the picture stays as bright as it was. What is nearly white has no room for that:
// there the lines are weaker, as they were on a monitor, where a bright beam is wider.

#include "light.hlsl"

cbuffer Settings : register(b0, space3) {
  float scale; // how many pixels of the window show one of the picture, across and down
  float lines; // how much darker the gaps between the lines are, from 0 to 1
  float dots;  // how much the phosphors differ, from 0 to 1
  float blur;  // how far a pixel runs into the next one, of its width
};

static const float whiteShare = 0.12; // how much of the lines and dots is left in white
static const float pi = 3.14159265;

// From the phosphors of the time (P22: red 0.647, 0.343, green 0.310, 0.594, blue 0.148, 0.062) and
// a white of 7000 K to the colors of sRGB. Monitors were often set to 7800 K or more. But then white
// loses a seventh of its light here, as there cannot be more blue than all.
static const float3x3 fromPhosphors = {
  0.9212, 0.0526, -0.0126,
  0.0099, 0.9866, 0.0075,
  -0.0138, -0.0030, 1.0913};

// How much of what lies at `edge` is on the left of `at`. The way from none to all is `width` long.
float passed(float edge, float at, float width) {
  return smoothstep(-width / 2, width / 2, at - edge);
}

float4 main(Place place) : SV_Target {
  float2 size = sizeOfPicture();
  float2 at = place.inPicture * size;
  float width = 1 / scale + blur;
  int2 first = int2(floor(at - width / 2)), last = int2(floor(at + width / 2));
  float3 light = 0;
  for (int y = first.y; y <= last.y; y++) {
    float3 row = 0;
    for (int x = first.x; x <= last.x; x++)
      row += toLight(colorAt(int2(x, y), size)) *
             (passed(x, at.x, width) - passed(x + 1, at.x, width));
    light += row * (passed(y, at.y, width) - passed(y + 1, at.y, width));
  }
  light = max(mul(fromPhosphors, light), 0);

  // Where in its line is this? With more than two pixels for each line, its middle is bright. With
  // two or less, every other row of the window is bright, whatever is there: only that is even.
  int2 pixel = int2(at * scale);
  float beam = scale < 2.25 ? 1 - 2 * (pixel.y % 2) : cos(2 * pi * (at.y - 0.5));

  // Three phosphors beside each other, and in the next row between those. With only two pixels for
  // all three, red and blue share one.
  int across = max(2, int(round(scale / 1.5)));
  float turn = float(pixel.x) / across + 0.5 * (pixel.y % 2);
  float3 phosphor = across == 2 ? cos(2 * pi * (turn - float3(0, 0.5, 0)))
                                : cos(2 * pi * (turn - float3(0, 1, 2) / 3));

  float3 share = lerp(1, whiteShare, saturate(light));
  float3 bright = (1 + share * lines * beam) * (1 + share * dots * phosphor);
  float3 most = light * (1 + share * lines) * (1 + share * dots);
  float room = min(1, 1 / max(max(most.r, most.g), max(most.b, 0.0001)));
  return float4(toColor(saturate(light * bright * room)), 1);
}
