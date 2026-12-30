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
    uint2 _54 = uint2(picture.get_width(), picture.get_height());
    float2 _59 = float2(float(_54.x), float(_54.y));
    float2 _60 = fwidth(in.in_var_TEXCOORD1);
    float2 _62 = precise::max(_60 * _59, float2(9.9999997473787516355514526367188e-05));
    float2 _65 = (in.in_var_TEXCOORD1 * _59) - (_62 * float2(0.5));
    float2 _66 = _65 + _62;
    float _71;
    float3 _74;
    int _76;
    _71 = 0.0;
    _74 = float3(0.0);
    _76 = int(floor(_65.y));
    float _72;
    float3 _75;
    for (; _76 < int(ceil(_66.y)); _71 = _72, _74 = _75, _76++)
    {
        int _86 = int(floor(_65.x));
        _72 = _71;
        _75 = _74;
        for (int _91 = _86; _91 < int(ceil(_66.x)); )
        {
            int _92 = _91 + 1;
            float2 _108 = precise::max(precise::min(_66, float2(float(_92), float(_76 + 1))) - precise::max(_65, float2(float(_91), float(_76))), float2(0.0));
            float _111 = _108.x * _108.y;
            float3 _122 = picture.read(uint2(int3(clamp(int2(_91, _76), int2(0), int2(_59) - int2(1)), 0).xy), 0).xyz;
            _72 += _111;
            _75 += (select(powr((_122 + float3(0.054999999701976776123046875)) * float3(0.947867333889007568359375), float3(2.400000095367431640625)), _122 * float3(0.077399380505084991455078125), _122 <= float3(0.040449999272823333740234375)) * _111);
            _91 = _92;
            continue;
        }
    }
    float3 _131 = _74 / float3(_71);
    out.out_var_SV_Target = float4(select((powr(_131, float3(0.4166666567325592041015625)) * 1.05499994754791259765625) - float3(0.054999999701976776123046875), _131 * 12.9200000762939453125, _131 <= float3(0.003130800090730190277099609375)), 1.0);
    return out;
}

