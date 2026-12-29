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
    uint2 _98 = uint2(picture.get_width(), picture.get_height());
    float2 _103 = float2(float(_98.x), float(_98.y));
    float2 _104 = in.in_var_TEXCOORD0 * _103;
    float _110 = (1.0 / Settings.scale) + Settings.blur;
    float _111 = _110 * 0.5;
    float2 _112 = float2(_111);
    int2 _115 = int2(floor(_104 - _112));
    int2 _118 = int2(floor(_104 + _112));
    int _119 = _115.y;
    float3 _121;
    _121 = float3(0.0);
    float3 _122;
    int _125;
    for (int _124 = _119; _124 <= _118.y; _121 = _122, _124 = _125)
    {
        int _130 = _115.x;
        float3 _132;
        _132 = float3(0.0);
        float3 _133;
        int _136;
        for (int _135 = _130; _135 <= _118.x; _132 = _133, _135 = _136)
        {
            int2 _141 = int2(_135, _124);
            float3 _317;
            do
            {
                int2 _147;
                float3 _218;
                do
                {
                    _147 = int2(_103) - int2(1);
                    float4 _154 = picture.read(uint2(int3(clamp(_141, int2(0), _147), 0).xy), 0);
                    float3 _155 = _154.xyz;
                    float _156 = _154.x;
                    float _157 = _154.y;
                    float _159 = _154.z;
                    float _160 = precise::max(precise::max(_156, _157), _159);
                    bool _165;
                    if ((isunordered(_160, 0.5) || _160 > 0.5))
                    {
                        _165 = _160 == 1.0;
                    }
                    else
                    {
                        _165 = true;
                    }
                    if (_165)
                    {
                        _218 = _155;
                        break;
                    }
                    float _168 = _160 - 0.5;
                    float _182;
                    int _185;
                    _182 = 1.0;
                    _185 = -2;
                    float _183;
                    for (; _185 <= 2; _182 = _183, _185 += 2)
                    {
                        _183 = _182;
                        for (int _193 = -2; _193 <= 2; )
                        {
                            float4 _205 = picture.read(uint2(int3(clamp(_141 + int2(_193, _185), int2(0), _147), 0).xy), 0);
                            _183 = precise::min(_183, precise::max(precise::max(_205.x, _205.y), _205.z));
                            _193 += 2;
                            continue;
                        }
                    }
                    _218 = _155 * (1.0 - ((((27.0 * ((Settings.spreading * _168) * _168)) * (1.0 - (_168 * 2.0))) * precise::max(1.0 - (precise::min(precise::min(_156, _157), _159) / _160), 1.0 - smoothstep(0.14000000059604644775390625, 0.180000007152557373046875, _182))) / _160));
                    break;
                } while(false);
                float _223 = precise::max(precise::max(_218.x, _218.y), _218.z);
                float3 _231 = select(powr((_218 + float3(0.054999999701976776123046875)) * float3(0.947867333889007568359375), float3(2.400000095367431640625)), _218 * float3(0.077399380505084991455078125), _218 <= float3(0.040449999272823333740234375));
                float3 _241 = float3(Settings.coloring);
                float3 _243 = _231 * powr(precise::max(mix(powr(_218, float3(2.400000095367431640625)), _231, float3(0.60000002384185791015625 * (1.0 - smoothstep(0.0, 0.64999997615814208984375, _223)))), float3(9.9999999747524270787835121154785e-07)) / precise::max(_231, float3(9.9999999747524270787835121154785e-07)), _241);
                float _245 = 1.0 - smoothstep(0.3499999940395355224609375, 0.5, _223);
                if (_245 == 0.0)
                {
                    _317 = _243;
                    break;
                }
                float _250;
                float3 _253;
                int _255;
                _250 = 0.0;
                _253 = float3(0.0);
                _255 = -2;
                float _251;
                float3 _254;
                for (; _255 <= 2; _250 = _251, _253 = _254, _255++)
                {
                    _251 = _250;
                    _254 = _253;
                    for (int _264 = -2; _264 <= 2; )
                    {
                        float3 _277 = picture.read(uint2(int3(clamp(_141 + int2(_264, _255), int2(0), _147), 0).xy), 0).xyz;
                        float3 _279 = abs(_277 - _218);
                        float _286 = 1.0 - smoothstep(0.07999999821186065673828125, 0.1599999964237213134765625, precise::max(precise::max(_279.x, _279.y), _279.z));
                        _251 += _286;
                        _254 += (_277 * _286);
                        _264++;
                        continue;
                    }
                }
                float3 _290 = precise::max(_253 / float3(_250), float3(0.0040000001899898052215576171875));
                float3 _303 = select(powr((_290 + float3(0.054999999701976776123046875)) * float3(0.947867333889007568359375), float3(2.400000095367431640625)), _290 * float3(0.077399380505084991455078125), _290 <= float3(0.040449999272823333740234375));
                _317 = mix(_243, (_231 * (_303 * powr(precise::max(mix(powr(_290, float3(2.400000095367431640625)), _303, float3(0.60000002384185791015625 * (1.0 - smoothstep(0.0, 0.64999997615814208984375, precise::max(precise::max(_290.x, _290.y), _290.z))))), float3(9.9999999747524270787835121154785e-07)) / precise::max(_303, float3(9.9999999747524270787835121154785e-07)), _241))) / _303, float3(_245));
                break;
            } while(false);
            float _319 = _104.x;
            float _320 = _110 * (-0.5);
            _136 = _135 + 1;
            _133 = _132 + (_317 * (smoothstep(_320, _111, _319 - float(_135)) - smoothstep(_320, _111, _319 - float(_136))));
        }
        float _329 = _104.y;
        float _330 = _110 * (-0.5);
        _125 = _124 + 1;
        _122 = _121 + (_132 * (smoothstep(_330, _111, _329 - float(_124)) - smoothstep(_330, _111, _329 - float(_125))));
    }
    float3 _343 = precise::max(mix(_121, _121 * float3x3(float3(0.921199977397918701171875, 0.0526000000536441802978515625, -0.012600000016391277313232421875), float3(0.0098999999463558197021484375, 0.986599981784820556640625, 0.0074999998323619365692138671875), float3(-0.013799999840557575225830078125, -0.0030000000260770320892333984375, 1.09130001068115234375)), float3(Settings.coloring)), float3(0.0));
    float _350;
    if (Settings.scale < 1.5)
    {
        _350 = 0.0;
    }
    else
    {
        _350 = Settings.lineShare;
    }
    int2 _366 = int2(_104 * Settings.scale);
    int _369 = int(Settings.dotWidth);
    float3 _388 = (float3(1.0) - fast::clamp(_343, float3(0.0), float3(1.0))) * (1.0 - (0.60000002384185791015625 * (1.0 - smoothstep(0.070000000298023223876953125, 0.12999999523162841796875, precise::max(precise::max(_343.x, _343.y), _343.z)))));
    float3 _399 = fast::clamp(_343 * ((float3(1.0) + ((_388 * _350) * cos(6.283185482025146484375 * ((_104.y * 0.5) - 0.5)))) * (float3(1.0) + ((_388 * Settings.dotShare) * cos((float3((float(_366.x) / float(_369)) + (0.5 * float((_366.y / ((_369 + 1) / 2)) - 2 * ((_366.y / ((_369 + 1) / 2)) / 2)))) - float3(0.0, 0.3333333432674407958984375, 0.666666686534881591796875)) * 6.283185482025146484375)))), float3(0.0), float3(1.0));
    out.out_var_SV_Target = float4(select((powr(_399, float3(0.4166666567325592041015625)) * 1.05499994754791259765625) - float3(0.054999999701976776123046875), _399 * 12.9200000762939453125, _399 <= float3(0.003130800090730190277099609375)), 1.0);
    return out;
}

