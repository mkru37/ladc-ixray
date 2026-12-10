#include "common.hlsli"

// Pixel - Lost Alpha DC sun gradient additive glow (calibrated for IX-Ray post-tonemap LDR backbuffer)
float4 main(p_TL I) : SV_Target
{
    float4 tex = s_base.Sample(smp_base, I.Tex0);
    float3 sunCol = saturate(L_sun_color.rgb);
    return float4(tex.rgb * sunCol * I.Color.w, tex.a * saturate(I.Color.w * 0.85f));
}
