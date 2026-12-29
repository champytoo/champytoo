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
    uint2 _99 = uint2(picture.get_width(), picture.get_height());
    float2 _104 = float2(float(_99.x), float(_99.y));
    float2 _105 = in.in_var_TEXCOORD0 * _104;
    float _111 = (1.0 / Settings.scale) + Settings.blur;
    float _112 = _111 * 0.5;
    float2 _113 = float2(_112);
    int2 _116 = int2(floor(_105 - _113));
    int2 _119 = int2(floor(_105 + _113));
    int _120 = _116.y;
    float3 _122;
    _122 = float3(0.0);
    float3 _123;
    int _126;
    for (int _125 = _120; _125 <= _119.y; _122 = _123, _125 = _126)
    {
        int _131 = _116.x;
        float3 _133;
        _133 = float3(0.0);
        float3 _134;
        int _137;
        for (int _136 = _131; _136 <= _119.x; _133 = _134, _136 = _137)
        {
            int2 _142 = int2(_136, _125);
            float3 _318;
            do
            {
                int2 _148;
                float3 _219;
                do
                {
                    _148 = int2(_104) - int2(1);
                    float4 _155 = picture.read(uint2(int3(clamp(_142, int2(0), _148), 0).xy), 0);
                    float3 _156 = _155.xyz;
                    float _157 = _155.x;
                    float _158 = _155.y;
                    float _160 = _155.z;
                    float _161 = precise::max(precise::max(_157, _158), _160);
                    bool _166;
                    if ((isunordered(_161, 0.5) || _161 > 0.5))
                    {
                        _166 = _161 == 1.0;
                    }
                    else
                    {
                        _166 = true;
                    }
                    if (_166)
                    {
                        _219 = _156;
                        break;
                    }
                    float _169 = _161 - 0.5;
                    float _183;
                    int _186;
                    _183 = 1.0;
                    _186 = -2;
                    float _184;
                    for (; _186 <= 2; _183 = _184, _186 += 2)
                    {
                        _184 = _183;
                        for (int _194 = -2; _194 <= 2; )
                        {
                            float4 _206 = picture.read(uint2(int3(clamp(_142 + int2(_194, _186), int2(0), _148), 0).xy), 0);
                            _184 = precise::min(_184, precise::max(precise::max(_206.x, _206.y), _206.z));
                            _194 += 2;
                            continue;
                        }
                    }
                    _219 = _156 * (1.0 - ((((27.0 * ((Settings.spreading * _169) * _169)) * (1.0 - (_169 * 2.0))) * precise::max(1.0 - (precise::min(precise::min(_157, _158), _160) / _161), 1.0 - smoothstep(0.14000000059604644775390625, 0.180000007152557373046875, _183))) / _161));
                    break;
                } while(false);
                float _224 = precise::max(precise::max(_219.x, _219.y), _219.z);
                float3 _232 = select(powr((_219 + float3(0.054999999701976776123046875)) * float3(0.947867333889007568359375), float3(2.400000095367431640625)), _219 * float3(0.077399380505084991455078125), _219 <= float3(0.040449999272823333740234375));
                float3 _242 = float3(Settings.coloring);
                float3 _244 = _232 * powr(precise::max(mix(powr(_219, float3(2.400000095367431640625)), _232, float3(0.1500000059604644775390625 * (1.0 - smoothstep(0.0, 0.4000000059604644775390625, _224)))), float3(9.9999999747524270787835121154785e-07)) / precise::max(_232, float3(9.9999999747524270787835121154785e-07)), _242);
                float _246 = 1.0 - smoothstep(0.3499999940395355224609375, 0.5, _224);
                if (_246 == 0.0)
                {
                    _318 = _244;
                    break;
                }
                float _251;
                float3 _254;
                int _256;
                _251 = 0.0;
                _254 = float3(0.0);
                _256 = -2;
                float _252;
                float3 _255;
                for (; _256 <= 2; _251 = _252, _254 = _255, _256++)
                {
                    _252 = _251;
                    _255 = _254;
                    for (int _265 = -2; _265 <= 2; )
                    {
                        float3 _278 = picture.read(uint2(int3(clamp(_142 + int2(_265, _256), int2(0), _148), 0).xy), 0).xyz;
                        float3 _280 = abs(_278 - _219);
                        float _287 = 1.0 - smoothstep(0.07999999821186065673828125, 0.1599999964237213134765625, precise::max(precise::max(_280.x, _280.y), _280.z));
                        _252 += _287;
                        _255 += (_278 * _287);
                        _265++;
                        continue;
                    }
                }
                float3 _291 = precise::max(_254 / float3(_251), float3(0.0040000001899898052215576171875));
                float3 _304 = select(powr((_291 + float3(0.054999999701976776123046875)) * float3(0.947867333889007568359375), float3(2.400000095367431640625)), _291 * float3(0.077399380505084991455078125), _291 <= float3(0.040449999272823333740234375));
                _318 = mix(_244, (_232 * (_304 * powr(precise::max(mix(powr(_291, float3(2.400000095367431640625)), _304, float3(0.1500000059604644775390625 * (1.0 - smoothstep(0.0, 0.4000000059604644775390625, precise::max(precise::max(_291.x, _291.y), _291.z))))), float3(9.9999999747524270787835121154785e-07)) / precise::max(_304, float3(9.9999999747524270787835121154785e-07)), _242))) / _304, float3(_246));
                break;
            } while(false);
            float _320 = _105.x;
            float _321 = _111 * (-0.5);
            _137 = _136 + 1;
            _134 = _133 + (_318 * (smoothstep(_321, _112, _320 - float(_136)) - smoothstep(_321, _112, _320 - float(_137))));
        }
        float _330 = _105.y;
        float _331 = _111 * (-0.5);
        _126 = _125 + 1;
        _123 = _122 + (_133 * (smoothstep(_331, _112, _330 - float(_125)) - smoothstep(_331, _112, _330 - float(_126))));
    }
    float3 _344 = precise::max(mix(_122, _122 * float3x3(float3(0.921199977397918701171875, 0.0526000000536441802978515625, -0.012600000016391277313232421875), float3(0.0098999999463558197021484375, 0.986599981784820556640625, 0.0074999998323619365692138671875), float3(-0.013799999840557575225830078125, -0.0030000000260770320892333984375, 1.09130001068115234375)), float3(Settings.coloring)), float3(0.0));
    float _351;
    if (Settings.scale < 1.5)
    {
        _351 = 0.0;
    }
    else
    {
        _351 = Settings.lineShare;
    }
    int2 _367 = int2(_105 * Settings.scale);
    int _370 = int(Settings.dotWidth);
    float3 _389 = (float3(1.0) - fast::clamp(_344, float3(0.0), float3(1.0))) * (1.0 - (0.60000002384185791015625 * (1.0 - smoothstep(0.070000000298023223876953125, 0.12999999523162841796875, precise::max(precise::max(_344.x, _344.y), _344.z)))));
    float3 _400 = fast::clamp(_344 * ((float3(1.0) + ((_389 * _351) * cos(6.283185482025146484375 * ((_105.y * 0.5) - 0.5)))) * (float3(1.0) + ((_389 * Settings.dotShare) * cos((float3((float(_367.x) / float(_370)) + (0.5 * float((_367.y / ((_370 + 1) / 2)) - 2 * ((_367.y / ((_370 + 1) / 2)) / 2)))) - float3(0.0, 0.3333333432674407958984375, 0.666666686534881591796875)) * 6.283185482025146484375)))), float3(0.0), float3(1.0));
    out.out_var_SV_Target = float4(select((powr(_400, float3(0.4166666567325592041015625)) * 1.05499994754791259765625) - float3(0.054999999701976776123046875), _400 * 12.9200000762939453125, _400 <= float3(0.003130800090730190277099609375)), 1.0);
    return out;
}

