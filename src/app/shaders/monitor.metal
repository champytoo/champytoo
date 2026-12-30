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
    uint2 _100 = uint2(picture.get_width(), picture.get_height());
    float2 _105 = float2(float(_100.x), float(_100.y));
    int2 _107 = int2(in.in_var_TEXCOORD1 * _105);
    float _113 = 1.0 - smoothstep(Settings.edge * (-0.5), Settings.edge * 0.5, 0.5);
    float3 _115;
    _115 = float3(0.0);
    float3 _116;
    for (int _118 = -1; _118 <= 1; _115 = _116, _118++)
    {
        _116 = _115;
        float3 _124;
        for (int _126 = -1; _126 <= 1; _116 = _124, _126++)
        {
            float _137;
            if (_126 == 0)
            {
                _137 = 1.0 - (2.0 * _113);
            }
            else
            {
                _137 = _113;
            }
            float _144;
            if (_118 == 0)
            {
                _144 = 1.0 - (2.0 * _113);
            }
            else
            {
                _144 = _113;
            }
            float _145 = _137 * _144;
            if (_145 > 0.0)
            {
                float3 _160 = picture.read(uint2(int3(clamp(_107 + int2(_126, _118), int2(0), int2(_105) - int2(1)), 0).xy), 0).xyz;
                _124 = _116 + (select(powr((_160 + float3(0.054999999701976776123046875)) * float3(0.947867333889007568359375), float3(2.400000095367431640625)), _160 * float3(0.077399380505084991455078125), _160 <= float3(0.040449999272823333740234375)) * _145);
            }
            else
            {
                _124 = _116;
            }
        }
    }
    float3 _285;
    float3 _174 = select((powr(_115, float3(0.4166666567325592041015625)) * 1.05499994754791259765625) - float3(0.054999999701976776123046875), _115 * 12.9200000762939453125, _115 <= float3(0.003130800090730190277099609375));
    float3 _382;
    do
    {
        float3 _250;
        do
        {
            float _179 = _174.x;
            float _180 = _174.y;
            float _182 = _174.z;
            float _183 = precise::max(precise::max(_179, _180), _182);
            bool _188;
            if ((isunordered(_183, 0.5) || _183 > 0.5))
            {
                _188 = _183 == 1.0;
            }
            else
            {
                _188 = true;
            }
            if (_188)
            {
                _250 = _174;
                break;
            }
            float _191 = _183 - 0.5;
            float _205;
            int _208;
            _205 = 1.0;
            _208 = -2;
            float _206;
            for (; _208 <= 2; _205 = _206, _208 += 2)
            {
                _206 = _205;
                for (int _216 = -2; _216 <= 2; )
                {
                    float4 _237 = picture.read(uint2(int3(clamp(_107 + int2(rint(float2(float(_216), float(_208)) * Settings.scale)), int2(0), int2(_105) - int2(1)), 0).xy), 0);
                    _206 = precise::min(_206, precise::max(precise::max(_237.x, _237.y), _237.z));
                    _216 += 2;
                    continue;
                }
            }
            _250 = _174 * (1.0 - ((((27.0 * ((Settings.spreading * _191) * _191)) * (1.0 - (_191 * 2.0))) * precise::max(1.0 - (precise::min(precise::min(_179, _180), _182) / _183), 1.0 - smoothstep(0.14000000059604644775390625, 0.180000007152557373046875, _205))) / _183));
            break;
        } while(false);
        float _255 = precise::max(precise::max(_250.x, _250.y), _250.z);
        float3 _258 = float3(_255);
        float3 _276 = select(powr((_250 + float3(0.054999999701976776123046875)) * float3(0.947867333889007568359375), float3(2.400000095367431640625)), _250 * float3(0.077399380505084991455078125), _250 <= float3(0.040449999272823333740234375));
        _285 = float3(Settings.coloring);
        float3 _287 = _276 * powr(mix(mix(precise::max(powr(_258, float3(2.400000095367431640625)), float3(9.9999999747524270787835121154785e-07)) / precise::max(select(powr((_258 + float3(0.054999999701976776123046875)) * float3(0.947867333889007568359375), float3(2.400000095367431640625)), _258 * float3(0.077399380505084991455078125), _258 <= float3(0.040449999272823333740234375)), float3(9.9999999747524270787835121154785e-07)), precise::max(powr(_250, float3(2.400000095367431640625)), float3(9.9999999747524270787835121154785e-07)) / precise::max(_276, float3(9.9999999747524270787835121154785e-07)), float3(0.3300000131130218505859375)), float3(1.0), float3(0.60000002384185791015625 * (1.0 - smoothstep(0.0, 0.64999997615814208984375, _255)))), _285);
        float _289 = 1.0 - smoothstep(0.3499999940395355224609375, 0.5, _255);
        if (_289 == 0.0)
        {
            _382 = _287;
            break;
        }
        float _294;
        float3 _297;
        int _299;
        _294 = 0.0;
        _297 = float3(0.0);
        _299 = -2;
        float _295;
        float3 _298;
        for (; _299 <= 2; _294 = _295, _297 = _298, _299++)
        {
            _295 = _294;
            _298 = _297;
            for (int _308 = -2; _308 <= 2; )
            {
                float3 _330 = picture.read(uint2(int3(clamp(_107 + int2(rint(float2(float(_308), float(_299)) * Settings.scale)), int2(0), int2(_105) - int2(1)), 0).xy), 0).xyz;
                float3 _332 = abs(_330 - _250);
                float _339 = 1.0 - smoothstep(0.07999999821186065673828125, 0.1599999964237213134765625, precise::max(precise::max(_332.x, _332.y), _332.z));
                _295 += _339;
                _298 += (_330 * _339);
                _308++;
                continue;
            }
        }
        float3 _343 = precise::max(_297 / float3(_294), float3(0.0040000001899898052215576171875));
        float _348 = precise::max(precise::max(_343.x, _343.y), _343.z);
        float3 _351 = float3(_348);
        float3 _369 = select(powr((_343 + float3(0.054999999701976776123046875)) * float3(0.947867333889007568359375), float3(2.400000095367431640625)), _343 * float3(0.077399380505084991455078125), _343 <= float3(0.040449999272823333740234375));
        _382 = mix(_287, (_276 * (_369 * powr(mix(mix(precise::max(powr(_351, float3(2.400000095367431640625)), float3(9.9999999747524270787835121154785e-07)) / precise::max(select(powr((_351 + float3(0.054999999701976776123046875)) * float3(0.947867333889007568359375), float3(2.400000095367431640625)), _351 * float3(0.077399380505084991455078125), _351 <= float3(0.040449999272823333740234375)), float3(9.9999999747524270787835121154785e-07)), precise::max(powr(_343, float3(2.400000095367431640625)), float3(9.9999999747524270787835121154785e-07)) / precise::max(_369, float3(9.9999999747524270787835121154785e-07)), float3(0.3300000131130218505859375)), float3(1.0), float3(0.60000002384185791015625 * (1.0 - smoothstep(0.0, 0.64999997615814208984375, _348)))), _285))) / _369, float3(_289));
        break;
    } while(false);
    float3 _385 = precise::max(mix(_382, _382 * float3x3(float3(0.943000018596649169921875, 0.0524999983608722686767578125, -0.01200000010430812835693359375), float3(0.010099999606609344482421875, 0.984600007534027099609375, 0.007199999876320362091064453125), float3(-0.01410000026226043701171875, -0.00289999996311962604522705078125, 1.0469000339508056640625)), _285), float3(0.0));
    int _395 = _107.y;
    int _407 = int(Settings.dotWidth);
    float3 _425 = (float3(1.0) - fast::clamp(_385, float3(0.0), float3(1.0))) * (1.0 - (0.60000002384185791015625 * (1.0 - smoothstep(0.070000000298023223876953125, 0.12999999523162841796875, precise::max(precise::max(_385.x, _385.y), _385.z)))));
    float3 _438 = fast::clamp(_385 * ((float3(1.0) + ((_425 * Settings.lineShare) * cos(6.283185482025146484375 * ((((float(_395) + 0.5) / Settings.scale) * 0.5) - 0.5)))) * (float3(1.0) + ((_425 * Settings.dotShare) * cos((float3((float(_107.x) / float(_407)) + (0.5 * float((_395 / ((_407 + 1) / 2)) - 2 * ((_395 / ((_407 + 1) / 2)) / 2)))) - float3(0.0, 0.3333333432674407958984375, 0.666666686534881591796875)) * 6.283185482025146484375)))), float3(0.0), float3(1.0));
    out.out_var_SV_Target = float4(select((powr(_438, float3(0.4166666567325592041015625)) * 1.05499994754791259765625) - float3(0.054999999701976776123046875), _438 * 12.9200000762939453125, _438 <= float3(0.003130800090730190277099609375)), 1.0);
    return out;
}

