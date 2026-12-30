#ifndef LIGHT_BEAM_HLSLI
#define LIGHT_BEAM_HLSLI

uniform float4 Ldynamic_beam_shape; // Core size, beam size, inner radius, spill level.
uniform float4 Ldynamic_beam_tone;
uniform float4 Ldynamic_beam_range; // Reference distance squared, near boost limit, inverse ring width, inverse edge radius.

bool LightBeamEnabled()
{
	return Ldynamic_beam_range.w > 0.0f;
}

float LightBeamAttenuation(float3 PointToLight, float LightInvRadius2, float NearBoost)
{
	float DistanceSqr = dot(PointToLight, PointToLight);
	float Window = saturate(1.0f - DistanceSqr * LightInvRadius2);
#ifdef USE_LEGACY_LIGHT
	// Legacy lighting omits the PBR 1/PI diffuse normalization and operates in gamma space,
	// so the raw 2.5x near-field boost severely overexposes indoor walls at close range.
	// Use a smooth shoulder that keeps outdoor reach while preventing close-up clipping.
	float RefDist2 = Ldynamic_beam_range.x;
	float SoftCap = min(NearBoost, 0.90f);
	float InverseSquare = (RefDist2 * SoftCap) / max(RefDist2 + DistanceSqr * SoftCap, 1e-4f);
#else
	float InverseSquare = min(Ldynamic_beam_range.x / max(DistanceSqr, 1e-4f), NearBoost);
#endif
	return InverseSquare * Window * Window;
}

float LightBeamNormalOffset(float3 PointToLight, float3 Normal)
{
	float Distance = length(PointToLight);
	float Grazing = 1.0f - saturate(dot(Normal, -PointToLight / max(Distance, 1e-4f)));
	return 0.025f + Distance * (0.003f + 0.009f * Grazing);
}

float3 LightBeamProfile(float2 Uv)
{
	float Radius = length(Uv * 2.0f - 1.0f) * Ldynamic_beam_range.w;

	float CoreSize = Ldynamic_beam_shape.x;
	float BeamSize = Ldynamic_beam_shape.y;
	float BeamInner = Ldynamic_beam_shape.z;

	float CoreRatio = Radius / CoreSize;
	float Core = exp2(-CoreRatio * CoreRatio);
	float Beam = 1.0f - smoothstep(BeamInner, BeamSize, Radius);
	float SpillFade = 1.0f - smoothstep(BeamInner, 1.0f, Radius);
	float Spill = SpillFade * SpillFade * Ldynamic_beam_shape.w;

	float RingOffset = (Radius - lerp(BeamInner, BeamSize, 0.35f)) * Ldynamic_beam_range.z;
	float Ring = exp2(-RingOffset * RingOffset) * Ldynamic_beam_tone.y;

	float EdgeWindow = 1.0f - smoothstep(0.8f, 1.0f, Radius);
#ifdef USE_LEGACY_LIGHT
	// Match PBR energy normalization (1 / PI) and soften the center hotspot for legacy lighting.
	float Profile = (Beam + Core * (Ldynamic_beam_tone.x * 0.45f) + Spill + Ring) * EdgeWindow;
	float IntensityScale = Ldynamic_beam_tone.z * 0.31830989f;
#else
	float Profile = (Beam + Core * Ldynamic_beam_tone.x + Spill + Ring) * EdgeWindow;
	float IntensityScale = Ldynamic_beam_tone.z;
#endif

	float Warmth = Ldynamic_beam_tone.w * smoothstep(CoreSize, BeamSize, Radius);
	float3 Tint = lerp(float3(1.0f, 1.0f, 1.0f), float3(1.0f, 0.84f, 0.66f), Warmth);

	return Tint * (Profile * IntensityScale);
}

#endif
