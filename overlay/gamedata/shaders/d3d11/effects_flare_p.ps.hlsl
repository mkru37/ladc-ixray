#include "common.hlsli"

// Pixel - Lost Alpha DC lens flares (ported from LA DC r3/effects_flare_p.ps with /3 alpha scaling)
float4 main(p_TL I) : SV_Target
{
    float4 tex = s_base.Sample(smp_base, I.Tex0);
    float3 sunCol = saturate(L_sun_color.rgb);
    return float4(tex.rgb * sunCol * I.Color.w, tex.a * (I.Color.w / 3.0f));
}
