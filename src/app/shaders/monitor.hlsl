// The look of a monitor of 1997. The picture has as many pixels here as in the window.
//
// A real one drew a line for each of the 480 rows. Those are too fine to be seen on the screens of
// today, so one line here shows two rows. The game adds the glow afterwards (`monitor.nim`).
//
// All is counted as light. The lines and the phosphors only move light from one pixel of the window
// to the next, and do not make the picture darker. There is no more light than that of white. So the
// lines get weaker the brighter it is, as they did on a monitor, where a bright beam is wider.

#include "light.hlsl"

cbuffer Settings : register(b0, space3) {
  float scale; // how many pixels stand for one of the original's, across and down

  // How strong each effect is. At 0 there is none.
  float lineShare; // how much darker the gaps between the lines are, up to 1
  float dotShare;  // how much the phosphors differ, up to 1
  float coloring;  // 1 is for the colors of a monitor, and more is for even stronger ones
  float spreading; // how much light gray loses against white, at two thirds of the way
  float edge;      // how wide the way from one pixel to the next one is, of a pixel's width
  float dotWidth;  // how many pixels three phosphors take, red, green and blue

  float lineHeight; // from the middle of one line to that of the next, in pixels
};

static const float pi = 3.14159265;

// On dark parts of photos the lines and phosphors look like grain. So they are weaker where there is
// less light than `endOfCalm`, and from `calm` down they are weaker by `calmness`.
static const float calm = 0.07, endOfCalm = 0.13;
static const float calmness = 0.6;

// A stored number stood for less light on a CRT than it does on the screens of today, above all in
// dark places. So these were darker, and colors stronger.
static const float gamma = 2.4;

// But that left too little light in the dark parts of photos, and their grain stood out. So the
// colors darker than `endOfDark` get a part of the light that they have today, the darkest ones most.
static const float endOfDark = 0.65;
static const float lift = 0.6;

// Red, green and blue each lost light by themselves on a CRT. So the weaker ones of a color lost
// more, and it got purer, above all the reds. Only `purity` of that is left here: at 0 a color would
// lose its light as a whole, as its strongest part does.
static const float purity = 0.33;

// From the phosphors of the time (P22: red 0.647, 0.343, green 0.310, 0.594, blue 0.148, 0.062) and
// a white of 6700 K to the colors of sRGB, whose own has 6500 K. Monitors were often set to 7800 K or
// more. But then white loses a seventh of its light here, as there cannot be more blue than all, and
// on a screen that is a little blue itself, such as the Steam Deck's, already 7000 K is too much.
static const float3x3 fromPhosphors = {
  0.9430, 0.0525, -0.0120,
  0.0101, 0.9846, 0.0072,
  -0.0141, -0.0029, 1.0469};

// On a CRT, white stood out from light gray more than it does today. So colors between `middle` and
// the brightest get a little darker, by `spreading` at two thirds of the way.
static const float middle = 0.5;

// A light gray only does if there is black beside it. So names in a list get darker, as they have
// black shadows, but not the words on gray buttons, whose shadows have at least `shadowOnGray`.
static const float black = 0.14, shadowOnGray = 0.18;

float brightest(float3 color) { return max(max(color.r, color.g), color.b); }

// The color that many of the original's pixels away.
float3 colorBeside(int2 place, int x, int y, float2 size) {
  return colorAt(place + int2(round(float2(x, y) * scale)), size);
}

float darkestAround(int2 place, float2 size) {
  float darkest = 1;
  for (int y = -2; y <= 2; y += 2)
    for (int x = -2; x <= 2; x += 2)
      darkest = min(darkest, brightest(colorBeside(place, x, y, size)));
  return darkest;
}

// How much of its light each part of a color kept on a CRT. Black has none to lose.
float3 keptBy(float3 color) { return max(pow(color, gamma), 1e-6) / max(toLight(color), 1e-6); }

float3 lightOf(float3 color) {
  float most = brightest(color);
  float darkness = 1 - smoothstep(0, endOfDark, most);
  float3 kept = lerp(keptBy(most.xxx), keptBy(color), purity);
  return toLight(color) * pow(lerp(kept, 1, lift * darkness), coloring);
}

float3 spread(float3 color, int2 place, float2 size) {
  float most = brightest(color);
  if (most <= middle || most == 1) return color;
  float over = (most - middle) / (1 - middle);
  // With 6.75 the most of this, which is at two thirds of the way, is `spreading` itself.
  float less = spreading * 6.75 * over * over * (1 - over);
  float strength = 1 - min(min(color.r, color.g), color.b) / most; // of the color, 0 for a gray
  float besideBlack = 1 - smoothstep(black, shadowOnGray, darkestAround(place, size));
  return color * (1 - less * max(strength, besideBlack) / most);
}

// The light of a color at a place. A dark area gets darker as a whole, by what the usual color of its
// pixels loses. If each pixel got darker by itself, light and dark ones would be further apart than in
// the photo, and it would look grainy. Only colors near that of the pixel belong to its area.
float3 lightAt(float3 color, int2 place, float2 size) {
  color = spread(color, place, size);
  float3 own = lightOf(color);
  float darkness = 1 - smoothstep(0.35, 0.5, brightest(color));
  if (darkness == 0) return own;
  float3 sum = 0;
  float count = 0;
  for (int y = -2; y <= 2; y++)
    for (int x = -2; x <= 2; x++) {
      float3 other = colorBeside(place, x, y, size);
      float belongs = 1 - smoothstep(0.08, 0.16, brightest(abs(other - color)));
      sum += belongs * other;
      count += belongs;
    }
  float3 usual = max(sum / count, 0.004); // not black, which has no light to lose
  return lerp(own, toLight(color) * lightOf(usual) / toLight(usual), darkness);
}

// How much a pixel shows of the ones beside it, on each side: 0 if edges are as wide as a pixel.
float shareOfNext() { return 1 - smoothstep(-edge / 2, edge / 2, 0.5); }

// The color of a pixel, into which those around it run a little. They are mixed as light.
float3 softColorAt(int2 place, float2 size) {
  float share = shareOfNext();
  float3 light = 0;
  for (int y = -1; y <= 1; y++)
    for (int x = -1; x <= 1; x++) {
      float part = (x == 0 ? 1 - 2 * share : share) * (y == 0 ? 1 - 2 * share : share);
      if (part > 0) light += part * toLight(colorAt(place + int2(x, y), size));
    }
  return toColor(light);
}

float4 main(Place place) : SV_Target {
  float2 size = sizeOfPicture();
  int2 pixel = int2(place.inPicture * size);
  float3 light = lightAt(softColorAt(pixel, size), pixel, size);
  light = max(lerp(light, mul(fromPhosphors, light), coloring), 0);

  // The middle of each line is bright.
  float strength = 1 - calmness * (1 - smoothstep(calm, endOfCalm, brightest(light)));
  float beam = cos(2 * pi * ((pixel.y + 0.5) / lineHeight - 0.5));

  // Three phosphors beside each other, about half as high as all three are wide, and in the next row
  // between those. If the rows were only one pixel high, the eye would see nothing but gray.
  int across = int(dotWidth), down = (across + 1) / 2;
  float turn = float(pixel.x) / across + 0.5 * (pixel.y / down % 2);
  float3 phosphor = cos(2 * pi * (turn - float3(0, 1, 2) / 3));

  float3 share = strength * (1 - saturate(light));
  float3 bright = (1 + share * lineShare * beam) * (1 + share * dotShare * phosphor);
  return float4(toColor(saturate(light * bright)), 1);
}
