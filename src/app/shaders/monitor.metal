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
    float edge;
    float dotWidth;
    float lineHeight;
};

struct main0_out
{
    float4 out_var_SV_Target [[color(0)]];
};

struct main0_in
{
    float2 in_var_TEXCOORD1 [[user(locn1)]];
};

fragment main0_out main0(main0_in in [[stage_in]], constant type_Settings& Settings [[buffer(0)]], texture2d<float> picture [[texture(0)]])
{
    main0_out out = {};
    uint2 _101 = uint2(picture.get_width(), picture.get_height());
    float2 _106 = float2(float(_101.x), float(_101.y));
    int2 _108 = int2(in.in_var_TEXCOORD1 * _106);
    float _114 = 1.0 - smoothstep(Settings.edge * (-0.5), Settings.edge * 0.5, 0.5);
    float3 _116;
    _116 = float3(0.0);
    float3 _117;
    for (int _119 = -1; _119 <= 1; _116 = _117, _119++)
    {
        _117 = _116;
        float3 _125;
        for (int _127 = -1; _127 <= 1; _117 = _125, _127++)
        {
            float _138;
            if (_127 == 0)
            {
                _138 = 1.0 - (2.0 * _114);
            }
            else
            {
                _138 = _114;
            }
            float _145;
            if (_119 == 0)
            {
                _145 = 1.0 - (2.0 * _114);
            }
            else
            {
                _145 = _114;
            }
            float _146 = _138 * _145;
            if (_146 > 0.0)
            {
                float3 _161 = picture.read(uint2(int3(clamp(_108 + int2(_127, _119), int2(0), int2(_106) - int2(1)), 0).xy), 0).xyz;
                _125 = _117 + (select(powr((_161 + float3(0.054999999701976776123046875)) * float3(0.947867333889007568359375), float3(2.400000095367431640625)), _161 * float3(0.077399380505084991455078125), _161 <= float3(0.040449999272823333740234375)) * _146);
            }
            else
            {
                _125 = _117;
            }
        }
    }
    float3 _286;
    float3 _175 = select((powr(_116, float3(0.4166666567325592041015625)) * 1.05499994754791259765625) - float3(0.054999999701976776123046875), _116 * 12.9200000762939453125, _116 <= float3(0.003130800090730190277099609375));
    float3 _383;
    do
    {
        float3 _251;
        do
        {
            float _180 = _175.x;
            float _181 = _175.y;
            float _183 = _175.z;
            float _184 = precise::max(precise::max(_180, _181), _183);
            bool _189;
            if ((isunordered(_184, 0.5) || _184 > 0.5))
            {
                _189 = _184 == 1.0;
            }
            else
            {
                _189 = true;
            }
            if (_189)
            {
                _251 = _175;
                break;
            }
            float _192 = _184 - 0.5;
            float _206;
            int _209;
            _206 = 1.0;
            _209 = -2;
            float _207;
            for (; _209 <= 2; _206 = _207, _209 += 2)
            {
                _207 = _206;
                for (int _217 = -2; _217 <= 2; )
                {
                    float4 _238 = picture.read(uint2(int3(clamp(_108 + int2(rint(float2(float(_217), float(_209)) * Settings.scale)), int2(0), int2(_106) - int2(1)), 0).xy), 0);
                    _207 = precise::min(_207, precise::max(precise::max(_238.x, _238.y), _238.z));
                    _217 += 2;
                    continue;
                }
            }
            _251 = _175 * (1.0 - ((((27.0 * ((Settings.spreading * _192) * _192)) * (1.0 - (_192 * 2.0))) * precise::max(1.0 - (precise::min(precise::min(_180, _181), _183) / _184), 1.0 - smoothstep(0.14000000059604644775390625, 0.180000007152557373046875, _206))) / _184));
            break;
        } while(false);
        float _256 = precise::max(precise::max(_251.x, _251.y), _251.z);
        float3 _259 = float3(_256);
        float3 _277 = select(powr((_251 + float3(0.054999999701976776123046875)) * float3(0.947867333889007568359375), float3(2.400000095367431640625)), _251 * float3(0.077399380505084991455078125), _251 <= float3(0.040449999272823333740234375));
        _286 = float3(Settings.coloring);
        float3 _288 = _277 * powr(mix(mix(precise::max(powr(_259, float3(2.400000095367431640625)), float3(9.9999999747524270787835121154785e-07)) / precise::max(select(powr((_259 + float3(0.054999999701976776123046875)) * float3(0.947867333889007568359375), float3(2.400000095367431640625)), _259 * float3(0.077399380505084991455078125), _259 <= float3(0.040449999272823333740234375)), float3(9.9999999747524270787835121154785e-07)), precise::max(powr(_251, float3(2.400000095367431640625)), float3(9.9999999747524270787835121154785e-07)) / precise::max(_277, float3(9.9999999747524270787835121154785e-07)), float3(0.3300000131130218505859375)), float3(1.0), float3(0.60000002384185791015625 * (1.0 - smoothstep(0.0, 0.64999997615814208984375, _256)))), _286);
        float _290 = 1.0 - smoothstep(0.3499999940395355224609375, 0.5, _256);
        if (_290 == 0.0)
        {
            _383 = _288;
            break;
        }
        float _295;
        float3 _298;
        int _300;
        _295 = 0.0;
        _298 = float3(0.0);
        _300 = -2;
        float _296;
        float3 _299;
        for (; _300 <= 2; _295 = _296, _298 = _299, _300++)
        {
            _296 = _295;
            _299 = _298;
            for (int _309 = -2; _309 <= 2; )
            {
                float3 _331 = picture.read(uint2(int3(clamp(_108 + int2(rint(float2(float(_309), float(_300)) * Settings.scale)), int2(0), int2(_106) - int2(1)), 0).xy), 0).xyz;
                float3 _333 = abs(_331 - _251);
                float _340 = 1.0 - smoothstep(0.07999999821186065673828125, 0.1599999964237213134765625, precise::max(precise::max(_333.x, _333.y), _333.z));
                _296 += _340;
                _299 += (_331 * _340);
                _309++;
                continue;
            }
        }
        float3 _344 = precise::max(_298 / float3(_295), float3(0.0040000001899898052215576171875));
        float _349 = precise::max(precise::max(_344.x, _344.y), _344.z);
        float3 _352 = float3(_349);
        float3 _370 = select(powr((_344 + float3(0.054999999701976776123046875)) * float3(0.947867333889007568359375), float3(2.400000095367431640625)), _344 * float3(0.077399380505084991455078125), _344 <= float3(0.040449999272823333740234375));
        _383 = mix(_288, (_277 * (_370 * powr(mix(mix(precise::max(powr(_352, float3(2.400000095367431640625)), float3(9.9999999747524270787835121154785e-07)) / precise::max(select(powr((_352 + float3(0.054999999701976776123046875)) * float3(0.947867333889007568359375), float3(2.400000095367431640625)), _352 * float3(0.077399380505084991455078125), _352 <= float3(0.040449999272823333740234375)), float3(9.9999999747524270787835121154785e-07)), precise::max(powr(_344, float3(2.400000095367431640625)), float3(9.9999999747524270787835121154785e-07)) / precise::max(_370, float3(9.9999999747524270787835121154785e-07)), float3(0.3300000131130218505859375)), float3(1.0), float3(0.60000002384185791015625 * (1.0 - smoothstep(0.0, 0.64999997615814208984375, _349)))), _286))) / _370, float3(_290));
        break;
    } while(false);
    float3 _386 = precise::max(mix(_383, _383 * float3x3(float3(0.943000018596649169921875, 0.0524999983608722686767578125, -0.01200000010430812835693359375), float3(0.010099999606609344482421875, 0.984600007534027099609375, 0.007199999876320362091064453125), float3(-0.01410000026226043701171875, -0.00289999996311962604522705078125, 1.0469000339508056640625)), _286), float3(0.0));
    int _396 = _108.y;
    int _407 = int(Settings.dotWidth);
    float3 _425 = (float3(1.0) - fast::clamp(_386, float3(0.0), float3(1.0))) * (1.0 - (0.60000002384185791015625 * (1.0 - smoothstep(0.070000000298023223876953125, 0.12999999523162841796875, precise::max(precise::max(_386.x, _386.y), _386.z)))));
    float3 _438 = fast::clamp(_386 * ((float3(1.0) + ((_425 * Settings.lineShare) * cos(6.283185482025146484375 * (((float(_396) + 0.5) / Settings.lineHeight) - 0.5)))) * (float3(1.0) + ((_425 * Settings.dotShare) * cos((float3((float(_108.x) / float(_407)) + (0.5 * float((_396 / ((_407 + 1) / 2)) - 2 * ((_396 / ((_407 + 1) / 2)) / 2)))) - float3(0.0, 0.3333333432674407958984375, 0.666666686534881591796875)) * 6.283185482025146484375)))), float3(0.0), float3(1.0));
    out.out_var_SV_Target = float4(select((powr(_438, float3(0.4166666567325592041015625)) * 1.05499994754791259765625) - float3(0.054999999701976776123046875), _438 * 12.9200000762939453125, _438 <= float3(0.003130800090730190277099609375)), 1.0);
    return out;
}

