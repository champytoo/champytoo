#include <metal_stdlib>
#include <simd/simd.h>

using namespace metal;

struct type_Settings
{
    float strength;
};

struct main0_out
{
    float4 out_var_SV_Target [[color(0)]];
};

struct main0_in
{
    float2 in_var_TEXCOORD0 [[user(locn1)]];
};

fragment main0_out main0(main0_in in [[stage_in]], constant type_Settings& Settings [[buffer(0)]], texture2d<float> picture [[texture(0)]])
{
    main0_out out = {};
    uint2 _58 = uint2(picture.get_width(), picture.get_height());
    float2 _63 = float2(float(_58.x), float(_58.y));
    float2 _64 = fwidth(in.in_var_TEXCOORD0);
    float2 _66 = precise::max(_64 * _63, float2(9.9999997473787516355514526367188e-05));
    float2 _69 = (in.in_var_TEXCOORD0 * _63) - (_66 * float2(0.5));
    float2 _70 = _69 + _66;
    float3 _75;
    float _78;
    float3 _80;
    int _82;
    _75 = float3(0.0);
    _78 = 0.0;
    _80 = float3(0.0);
    _82 = int(floor(_69.y));
    float3 _76;
    float _79;
    float3 _81;
    for (; _82 < int(ceil(_70.y)); _75 = _76, _78 = _79, _80 = _81, _82++)
    {
        int _92 = int(floor(_69.x));
        _79 = _78;
        _76 = _75;
        _81 = _80;
        for (int _98 = _92; _98 < int(ceil(_70.x)); )
        {
            int _99 = _98 + 1;
            float2 _115 = precise::max(precise::min(_70, float2(float(_99), float(_82 + 1))) - precise::max(_69, float2(float(_98), float(_82))), float2(0.0));
            float _118 = _115.x * _115.y;
            float3 _129 = picture.read(uint2(int3(clamp(int2(_98, _82), int2(0), int2(_63) - int2(1)), 0).xy), 0).xyz;
            _79 += _118;
            _76 += (select(powr((_129 + float3(0.054999999701976776123046875)) * float3(0.947867333889007568359375), float3(2.400000095367431640625)), _129 * float3(0.077399380505084991455078125), _129 <= float3(0.040449999272823333740234375)) * _118);
            _81 += (_129 * _118);
            _98 = _99;
            continue;
        }
    }
    float3 _138 = float3(_78);
    float3 _140 = _75 / _138;
    out.out_var_SV_Target = float4(mix(_80 / _138, select((powr(_140, float3(0.4166666567325592041015625)) * 1.05499994754791259765625) - float3(0.054999999701976776123046875), _140 * 12.9200000762939453125, _140 <= float3(0.003130800090730190277099609375)), float3(Settings.strength)), 1.0);
    return out;
}

