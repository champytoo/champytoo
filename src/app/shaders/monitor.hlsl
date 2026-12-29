// The look of a monitor of 1997, on the game's own pixels.
//
// A real one drew a line for each of the 480 rows. Those are too fine to be seen on the screens of
// today, so one line here shows two rows. The game adds the glow afterwards (`monitor.nim`).
//
// All is counted as light. The lines and the phosphors only move light from one pixel of the window
// to the next, and do not make the picture darker. There is no more light than that of white. So the
// lines get weaker the brighter it is, as they did on a monitor, where a bright beam is wider.

#include "light.hlsl"

cbuffer Settings : register(b0, space3) {
  float scale; // how many pixels of the window show one of the picture, across and down
};

static const float rows = 2;         // how many rows of the picture one line shows
static const float lineShare = 0.13; // how much darker the gaps between the lines are, from 0 to 1
static const float dotShare = 0.18;  // how much the phosphors differ, from 0 to 1
static const float blur = 0.09;      // how far a pixel runs into the next one, of its width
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
static const float endOfDark = 0.4;
static const float lift = 0.15;

// From the phosphors of the time (P22: red 0.647, 0.343, green 0.310, 0.594, blue 0.148, 0.062) and
// a white of 7000 K to the colors of sRGB. Monitors were often set to 7800 K or more. But then white
// loses a seventh of its light here, as there cannot be more blue than all.
static const float3x3 fromPhosphors = {
  0.9212, 0.0526, -0.0126,
  0.0099, 0.9866, 0.0075,
  -0.0138, -0.0030, 1.0913};

// On a CRT, white stood out from light gray more than it does today. So colors between `middle` and
// the brightest get a little darker, by `spreading` at two thirds of the way.
static const float middle = 0.5;
static const float spreading = 0.025;

// A light gray only does if there is black beside it. So names in a list get darker, as they have
// black shadows, but not the words on gray buttons, whose shadows have at least `shadowOnGray`.
static const float black = 0.14, shadowOnGray = 0.18;

float brightest(float3 color) { return max(max(color.r, color.g), color.b); }

float darkestAround(int2 place, float2 size) {
  float darkest = 1;
  for (int y = -2; y <= 2; y += 2)
    for (int x = -2; x <= 2; x += 2)
      darkest = min(darkest, brightest(colorAt(place + int2(x, y), size)));
  return darkest;
}

float3 lightOf(float3 color) {
  float darkness = 1 - smoothstep(0, endOfDark, brightest(color));
  return lerp(pow(color, gamma), toLight(color), lift * darkness);
}

float3 spreadColorAt(int2 place, float2 size) {
  float3 color = colorAt(place, size);
  float most = brightest(color);
  if (most <= middle || most == 1) return color;
  float over = (most - middle) / (1 - middle);
  float less = spreading * 6.75 * over * over * (1 - over);
  float strength = 1 - min(min(color.r, color.g), color.b) / most; // of the color, 0 for a gray
  float besideBlack = 1 - smoothstep(black, shadowOnGray, darkestAround(place, size));
  return color * (1 - less * max(strength, besideBlack) / most);
}

// The light of a pixel. A dark area gets darker as a whole, by what the usual color of its pixels
// loses. If each pixel got darker by itself, light and dark ones would be further apart than in the
// photo, and it would look grainy. Only colors near that of the pixel belong to its area.
float3 lightAt(int2 place, float2 size) {
  float3 color = spreadColorAt(place, size);
  float3 own = lightOf(color);
  float darkness = 1 - smoothstep(0.35, 0.5, brightest(color));
  if (darkness == 0) return own;
  float3 sum = 0;
  float count = 0;
  for (int y = -2; y <= 2; y++)
    for (int x = -2; x <= 2; x++) {
      float3 other = colorAt(place + int2(x, y), size);
      float belongs = 1 - smoothstep(0.08, 0.16, brightest(abs(other - color)));
      sum += belongs * other;
      count += belongs;
    }
  float3 usual = max(sum / count, 0.004); // not black, which has no light to lose
  return lerp(own, toLight(color) * lightOf(usual) / toLight(usual), darkness);
}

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
      row += lightAt(int2(x, y), size) *
             (passed(x, at.x, width) - passed(x + 1, at.x, width));
    light += row * (passed(y, at.y, width) - passed(y + 1, at.y, width));
  }
  light = max(mul(fromPhosphors, light), 0);

  // The middle of each line is bright. In a small window there is no room for lines, and less for
  // the phosphors.
  float lines = scale < 1.5 ? 0 : lineShare, dots = scale < 3 ? dotShare / 2 : dotShare;
  float strength = 1 - calmness * (1 - smoothstep(calm, endOfCalm, brightest(light)));
  float beam = cos(2 * pi * (at.y / rows - 0.5));

  // Three phosphors beside each other, and in the next row between those. With only two pixels for
  // all three, red and blue share one.
  int2 pixel = int2(at * scale);
  int across = max(2, int(round(scale)));
  float turn = float(pixel.x) / across + 0.5 * (pixel.y % 2);
  float3 phosphor = across == 2 ? cos(2 * pi * (turn - float3(0, 0.5, 0)))
                                : cos(2 * pi * (turn - float3(0, 1, 2) / 3));

  float3 share = strength * (1 - saturate(light));
  float3 bright = (1 + share * lines * beam) * (1 + share * dots * phosphor);
  return float4(toColor(saturate(light * bright)), 1);
}
