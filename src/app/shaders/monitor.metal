#include <metal_stdlib>
#include <simd/simd.h>

using namespace metal;

struct type_Settings
{
    float scale;
    float lines;
    float dots;
    float blur;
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
    uint2 _81 = uint2(picture.get_width(), picture.get_height());
    float2 _86 = float2(float(_81.x), float(_81.y));
    float2 _87 = in.in_var_TEXCOORD0 * _86;
    float _93 = (1.0 / Settings.scale) + Settings.blur;
    float _94 = _93 * 0.5;
    float2 _95 = float2(_94);
    int2 _98 = int2(floor(_87 - _95));
    int2 _101 = int2(floor(_87 + _95));
    float3 _104;
    int _107;
    _104 = float3(0.0);
    _107 = _98.y;
    float3 _105;
    int _108;
    for (; _107 <= _101.y; _104 = _105, _107 = _108)
    {
        int _113 = _98.x;
        float3 _115;
        _115 = float3(0.0);
        for (int _118 = _113; _118 <= _101.x; )
        {
            float3 _133 = picture.read(uint2(int3(clamp(int2(_118, _107), int2(0), int2(_86) - int2(1)), 0).xy), 0).xyz;
            float _141 = _87.x;
            float _142 = _93 * (-0.5);
            int _119 = _118 + 1;
            _115 += (select(powr((_133 + float3(0.054999999701976776123046875)) * float3(0.947867333889007568359375), float3(2.400000095367431640625)), _133 * float3(0.077399380505084991455078125), _133 <= float3(0.040449999272823333740234375)) * (smoothstep(_142, _94, _141 - float(_118)) - smoothstep(_142, _94, _141 - float(_119))));
            _118 = _119;
            continue;
        }
        float _151 = _87.y;
        float _152 = _93 * (-0.5);
        _108 = _107 + 1;
        _105 = _104 + (_115 * (smoothstep(_152, _94, _151 - float(_107)) - smoothstep(_152, _94, _151 - float(_108))));
    }
    float3 _161 = precise::max(_104 * float3x3(float3(0.921199977397918701171875, 0.0526000000536441802978515625, -0.012600000016391277313232421875), float3(0.0098999999463558197021484375, 0.986599981784820556640625, 0.0074999998323619365692138671875), float3(-0.013799999840557575225830078125, -0.0030000000260770320892333984375, 1.09130001068115234375)), float3(0.0));
    int2 _163 = int2(_87 * Settings.scale);
    float _177;
    if (Settings.scale < 2.25)
    {
        _177 = float(1 - (2 * (_163.y - 2 * (_163.y / 2))));
    }
    else
    {
        _177 = cos(6.283185482025146484375 * (_87.y - 0.5));
    }
    int _181 = max(2, int(rint(Settings.scale * 0.666666686534881591796875)));
    float _190 = (float(_163.x) / float(_181)) + (0.5 * float(_163.y - 2 * (_163.y / 2)));
    float3 _203;
    if (_181 == 2)
    {
        _203 = cos((float3(_190) - float3(0.0, 0.5, 0.0)) * 6.283185482025146484375);
    }
    else
    {
        _203 = cos((float3(_190) - float3(0.0, 0.3333333432674407958984375, 0.666666686534881591796875)) * 6.283185482025146484375);
    }
    float3 _205 = mix(float3(1.0), float3(0.119999997317790985107421875), fast::clamp(_161, float3(0.0), float3(1.0)));
    float3 _208 = _205 * Settings.lines;
    float3 _213 = _205 * Settings.dots;
    float3 _220 = (_161 * (float3(1.0) + _208)) * (float3(1.0) + _213);
    float3 _231 = fast::clamp((_161 * ((float3(1.0) + (_208 * _177)) * (float3(1.0) + (_213 * _203)))) * precise::min(1.0, 1.0 / precise::max(precise::max(_220.x, _220.y), precise::max(_220.z, 9.9999997473787516355514526367188e-05))), float3(0.0), float3(1.0));
    out.out_var_SV_Target = float4(select((powr(_231, float3(0.4166666567325592041015625)) * 1.05499994754791259765625) - float3(0.054999999701976776123046875), _231 * 12.9200000762939453125, _231 <= float3(0.003130800090730190277099609375)), 1.0);
    return out;
}

