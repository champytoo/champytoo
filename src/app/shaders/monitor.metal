#include <metal_stdlib>
#include <simd/simd.h>

using namespace metal;

struct type_Settings
{
    float scale;
    float lineShare;
    float dotShare;
    float coloring;
    float spreading;
    float blur;
    float dotWidth;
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
    uint2 _100 = uint2(picture.get_width(), picture.get_height());
    float2 _105 = float2(float(_100.x), float(_100.y));
    float2 _106 = in.in_var_TEXCOORD0 * _105;
    float _112 = (1.0 / Settings.scale) + Settings.blur;
    float _113 = _112 * 0.5;
    float2 _114 = float2(_113);
    int2 _117 = int2(floor(_106 - _114));
    int2 _120 = int2(floor(_106 + _114));
    int _121 = _117.y;
    float3 _123;
    _123 = float3(0.0);
    float3 _124;
    int _127;
    for (int _126 = _121; _126 <= _120.y; _123 = _124, _126 = _127)
    {
        int _132 = _117.x;
        float3 _134;
        _134 = float3(0.0);
        float3 _135;
        int _138;
        for (int _137 = _132; _137 <= _120.x; _134 = _135, _137 = _138)
        {
            int2 _143 = int2(_137, _126);
            float3 _343;
            do
            {
                int2 _149;
                float3 _220;
                do
                {
                    _149 = int2(_105) - int2(1);
                    float4 _156 = picture.read(uint2(int3(clamp(_143, int2(0), _149), 0).xy), 0);
                    float3 _157 = _156.xyz;
                    float _158 = _156.x;
                    float _159 = _156.y;
                    float _161 = _156.z;
                    float _162 = precise::max(precise::max(_158, _159), _161);
                    bool _167;
                    if ((isunordered(_162, 0.5) || _162 > 0.5))
                    {
                        _167 = _162 == 1.0;
                    }
                    else
                    {
                        _167 = true;
                    }
                    if (_167)
                    {
                        _220 = _157;
                        break;
                    }
                    float _170 = _162 - 0.5;
                    float _184;
                    int _187;
                    _184 = 1.0;
                    _187 = -2;
                    float _185;
                    for (; _187 <= 2; _184 = _185, _187 += 2)
                    {
                        _185 = _184;
                        for (int _195 = -2; _195 <= 2; )
                        {
                            float4 _207 = picture.read(uint2(int3(clamp(_143 + int2(_195, _187), int2(0), _149), 0).xy), 0);
                            _185 = precise::min(_185, precise::max(precise::max(_207.x, _207.y), _207.z));
                            _195 += 2;
                            continue;
                        }
                    }
                    _220 = _157 * (1.0 - ((((27.0 * ((Settings.spreading * _170) * _170)) * (1.0 - (_170 * 2.0))) * precise::max(1.0 - (precise::min(precise::min(_158, _159), _161) / _162), 1.0 - smoothstep(0.14000000059604644775390625, 0.180000007152557373046875, _184))) / _162));
                    break;
                } while(false);
                float _225 = precise::max(precise::max(_220.x, _220.y), _220.z);
                float3 _228 = float3(_225);
                float3 _246 = select(powr((_220 + float3(0.054999999701976776123046875)) * float3(0.947867333889007568359375), float3(2.400000095367431640625)), _220 * float3(0.077399380505084991455078125), _220 <= float3(0.040449999272823333740234375));
                float3 _255 = float3(Settings.coloring);
                float3 _257 = _246 * powr(mix(mix(precise::max(powr(_228, float3(2.400000095367431640625)), float3(9.9999999747524270787835121154785e-07)) / precise::max(select(powr((_228 + float3(0.054999999701976776123046875)) * float3(0.947867333889007568359375), float3(2.400000095367431640625)), _228 * float3(0.077399380505084991455078125), _228 <= float3(0.040449999272823333740234375)), float3(9.9999999747524270787835121154785e-07)), precise::max(powr(_220, float3(2.400000095367431640625)), float3(9.9999999747524270787835121154785e-07)) / precise::max(_246, float3(9.9999999747524270787835121154785e-07)), float3(0.3300000131130218505859375)), float3(1.0), float3(0.60000002384185791015625 * (1.0 - smoothstep(0.0, 0.64999997615814208984375, _225)))), _255);
                float _259 = 1.0 - smoothstep(0.3499999940395355224609375, 0.5, _225);
                if (_259 == 0.0)
                {
                    _343 = _257;
                    break;
                }
                float _264;
                float3 _267;
                int _269;
                _264 = 0.0;
                _267 = float3(0.0);
                _269 = -2;
                float _265;
                float3 _268;
                for (; _269 <= 2; _264 = _265, _267 = _268, _269++)
                {
                    _265 = _264;
                    _268 = _267;
                    for (int _278 = -2; _278 <= 2; )
                    {
                        float3 _291 = picture.read(uint2(int3(clamp(_143 + int2(_278, _269), int2(0), _149), 0).xy), 0).xyz;
                        float3 _293 = abs(_291 - _220);
                        float _300 = 1.0 - smoothstep(0.07999999821186065673828125, 0.1599999964237213134765625, precise::max(precise::max(_293.x, _293.y), _293.z));
                        _265 += _300;
                        _268 += (_291 * _300);
                        _278++;
                        continue;
                    }
                }
                float3 _304 = precise::max(_267 / float3(_264), float3(0.0040000001899898052215576171875));
                float _309 = precise::max(precise::max(_304.x, _304.y), _304.z);
                float3 _312 = float3(_309);
                float3 _330 = select(powr((_304 + float3(0.054999999701976776123046875)) * float3(0.947867333889007568359375), float3(2.400000095367431640625)), _304 * float3(0.077399380505084991455078125), _304 <= float3(0.040449999272823333740234375));
                _343 = mix(_257, (_246 * (_330 * powr(mix(mix(precise::max(powr(_312, float3(2.400000095367431640625)), float3(9.9999999747524270787835121154785e-07)) / precise::max(select(powr((_312 + float3(0.054999999701976776123046875)) * float3(0.947867333889007568359375), float3(2.400000095367431640625)), _312 * float3(0.077399380505084991455078125), _312 <= float3(0.040449999272823333740234375)), float3(9.9999999747524270787835121154785e-07)), precise::max(powr(_304, float3(2.400000095367431640625)), float3(9.9999999747524270787835121154785e-07)) / precise::max(_330, float3(9.9999999747524270787835121154785e-07)), float3(0.3300000131130218505859375)), float3(1.0), float3(0.60000002384185791015625 * (1.0 - smoothstep(0.0, 0.64999997615814208984375, _309)))), _255))) / _330, float3(_259));
                break;
            } while(false);
            float _345 = _106.x;
            float _346 = _112 * (-0.5);
            _138 = _137 + 1;
            _135 = _134 + (_343 * (smoothstep(_346, _113, _345 - float(_137)) - smoothstep(_346, _113, _345 - float(_138))));
        }
        float _355 = _106.y;
        float _356 = _112 * (-0.5);
        _127 = _126 + 1;
        _124 = _123 + (_134 * (smoothstep(_356, _113, _355 - float(_126)) - smoothstep(_356, _113, _355 - float(_127))));
    }
    float3 _369 = precise::max(mix(_123, _123 * float3x3(float3(0.943000018596649169921875, 0.0524999983608722686767578125, -0.01200000010430812835693359375), float3(0.010099999606609344482421875, 0.984600007534027099609375, 0.007199999876320362091064453125), float3(-0.01410000026226043701171875, -0.00289999996311962604522705078125, 1.0469000339508056640625)), float3(Settings.coloring)), float3(0.0));
    float _376;
    if (Settings.scale < 1.5)
    {
        _376 = 0.0;
    }
    else
    {
        _376 = Settings.lineShare;
    }
    int2 _392 = int2(_106 * Settings.scale);
    int _395 = int(Settings.dotWidth);
    float3 _414 = (float3(1.0) - fast::clamp(_369, float3(0.0), float3(1.0))) * (1.0 - (0.60000002384185791015625 * (1.0 - smoothstep(0.070000000298023223876953125, 0.12999999523162841796875, precise::max(precise::max(_369.x, _369.y), _369.z)))));
    float3 _425 = fast::clamp(_369 * ((float3(1.0) + ((_414 * _376) * cos(6.283185482025146484375 * ((_106.y * 0.5) - 0.5)))) * (float3(1.0) + ((_414 * Settings.dotShare) * cos((float3((float(_392.x) / float(_395)) + (0.5 * float((_392.y / ((_395 + 1) / 2)) - 2 * ((_392.y / ((_395 + 1) / 2)) / 2)))) - float3(0.0, 0.3333333432674407958984375, 0.666666686534881591796875)) * 6.283185482025146484375)))), float3(0.0), float3(1.0));
    out.out_var_SV_Target = float4(select((powr(_425, float3(0.4166666567325592041015625)) * 1.05499994754791259765625) - float3(0.054999999701976776123046875), _425 * 12.9200000762939453125, _425 <= float3(0.003130800090730190277099609375)), 1.0);
    return out;
}

