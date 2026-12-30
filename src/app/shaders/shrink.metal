#include <metal_stdlib>
#include <simd/simd.h>

using namespace metal;

struct main0_out
{
    float4 out_var_SV_Target [[color(0)]];
};

struct main0_in
{
    float2 in_var_TEXCOORD1 [[user(locn1)]];
};

fragment main0_out main0(main0_in in [[stage_in]], texture2d<float> picture [[texture(0)]])
{
    main0_out out = {};
    uint2 _37 = uint2(picture.get_width(), picture.get_height());
    float2 _42 = float2(float(_37.x), float(_37.y));
    float2 _43 = fwidth(in.in_var_TEXCOORD1);
    float2 _45 = precise::max(_43 * _42, float2(9.9999997473787516355514526367188e-05));
    float2 _48 = (in.in_var_TEXCOORD1 * _42) - (_45 * float2(0.5));
    float2 _49 = _48 + _45;
    float _54;
    float3 _57;
    int _59;
    _54 = 0.0;
    _57 = float3(0.0);
    _59 = int(floor(_48.y));
    float _55;
    float3 _58;
    for (; _59 < int(ceil(_49.y)); _54 = _55, _57 = _58, _59++)
    {
        int _69 = int(floor(_48.x));
        _55 = _54;
        _58 = _57;
        for (int _74 = _69; _74 < int(ceil(_49.x)); )
        {
            int _75 = _74 + 1;
            float2 _91 = precise::max(precise::min(_49, float2(float(_75), float(_59 + 1))) - precise::max(_48, float2(float(_74), float(_59))), float2(0.0));
            float _94 = _91.x * _91.y;
            _55 += _94;
            _58 += (picture.read(uint2(int3(clamp(int2(_74, _59), int2(0), int2(_42) - int2(1)), 0).xy), 0).xyz * _94);
            _74 = _75;
            continue;
        }
    }
    out.out_var_SV_Target = float4(_57 / float3(_54), 1.0);
    return out;
}

