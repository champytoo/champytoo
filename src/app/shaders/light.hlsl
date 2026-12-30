// What the programs here have in common: how much light a stored number stands for, and what SDL's
// "gpu" renderer gives to a program that draws a picture.

// Direct3D goes by the names behind the colons, and draws nothing if they are not the same as in SDL's
// own compiled program. SDL's source has others, `COLOR0` and `TEXCOORD0`, as its tool renames them.
struct Place {
  [[vk::location(0)]] float4 color : TEXCOORD0;
  [[vk::location(1)]] float2 inPicture : TEXCOORD1; // from 0 to 1, across and down
};

Texture2D picture : register(t0, space2);
SamplerState notUsed : register(s0, space2); // SDL has one for each picture

float3 toLight(float3 color) {
  return select(color <= 0.04045, color / 12.92, pow((color + 0.055) / 1.055, 2.4));
}

float3 toColor(float3 light) {
  return select(light <= 0.0031308, light * 12.92, 1.055 * pow(light, 1.0 / 2.4) - 0.055);
}

float2 sizeOfPicture() {
  float2 size;
  picture.GetDimensions(size.x, size.y);
  return size;
}

// The stored color of a pixel. Beyond the edges it is that of the edge.
float3 colorAt(int2 place, float2 size) {
  return picture.Load(int3(clamp(place, int2(0, 0), int2(size) - 1), 0)).rgb;
}
