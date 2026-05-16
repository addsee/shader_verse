#include <flutter/runtime_effect.glsl>

precision highp float;

uniform vec2 uSize;
uniform float uTime;
uniform vec2 uOffset;
uniform float uZoom;
uniform float uFocusFactor;
uniform vec3 uSelectedPlanetPos; 
uniform vec3 uSelectedPlanetColor;

// Control Uniforms
uniform float uCoronaIntensity;
uniform float uStarBrightness;
uniform float uLensingStrength;
uniform float uAuroraIntensity;

out vec4 fragColor;

// --- CORE UTILS ---
float hash(vec2 p) {
    p = fract(p * vec2(123.34, 456.21));
    p += dot(p, p + 45.32);
    return fract(p.x * p.y);
}

float noise(vec2 p) {
    vec2 i = floor(p);
    vec2 f = fract(p);
    f = f * f * (3.0 - 2.0 * f);
    float a = hash(i);
    float b = hash(i + vec2(1.0, 0.0));
    float c = hash(i + vec2(0.0, 1.0));
    float d = hash(i + vec2(1.0, 1.0));
    return mix(mix(a, b, f.x), mix(c, d, f.x), f.y);
}

float fbm(vec2 p) {
    float f = 0.0;
    float w = 0.5;
    for (int i = 0; i < 5; i++) {
        f += w * noise(p);
        p *= 2.0;
        w *= 0.5;
    }
    return f;
}

// --- FEATURE: SOLAR FIRE CORONA ---
vec3 getSolarFire(vec2 uv, vec2 sunPos) {
    vec2 dir = uv - sunPos;
    float dist = length(dir);
    float angle = atan(dir.y, dir.x);
    
    float fire = fbm(vec2(angle * 5.0, uTime * 0.8 + dist * 2.0));
    fire *= exp(-dist * 18.0);
    
    float glow = exp(-dist * 10.0);
    
    vec3 fireColor = mix(vec3(1.0, 0.3, 0.0), vec3(1.0, 0.8, 0.2), fire);
    return fireColor * (fire + glow * 0.4) * uCoronaIntensity;
}

// --- FEATURE: GRAVITATIONAL LENSING ---
vec2 applyLensing(vec2 uv, vec2 center) {
    vec2 d = uv - center;
    float r = length(d);
    if (r < 0.01) return uv;
    return uv + normalize(d) * ((uLensingStrength * 0.01) / (r + 0.1));
}

// --- PLANET RENDERING ---
void drawPlanet(vec2 uv, vec3 pos3D, float radius, vec3 color, bool isFocused, bool hasRings, bool hasAtmosphere, bool hasAurora, float camTilt, float camDist, inout float minDepth, inout vec3 outColor) {
    vec2 screenPos = vec2(pos3D.x, pos3D.z * camTilt + pos3D.y);
    float depth = pos3D.z + camDist;
    float scale = 3.0 / depth;
    float projRadius = radius * scale;
    
    if (isFocused) {
        projRadius = mix(projRadius, 0.38, uFocusFactor);
        screenPos = mix(screenPos, vec2(0.0), uFocusFactor);
    }

    vec2 dVec = uv - screenPos;
    float d = length(dVec);
    
    if (hasRings) {
        vec2 rVec = dVec;
        rVec.y /= camTilt;
        float rd = length(rVec);
        float rInner = projRadius * 1.4;
        float rOuter = projRadius * 2.2;
        if (rd > rInner && rd < rOuter && depth < minDepth) {
            bool inFront = rVec.y > 0.0;
            if (d > projRadius || inFront) {
                float rAlpha = smoothstep(rInner, rInner + 0.01, rd) * smoothstep(rOuter, rOuter - 0.01, rd);
                vec3 rColor = color * (0.6 + 0.4 * fbm(rVec * 15.0));
                float shadow = (rVec.y > 0.0 && abs(rVec.x) < projRadius) ? 0.3 : 1.0;
                outColor = mix(outColor, rColor * shadow, rAlpha * 0.7);
                if (inFront) minDepth = depth - 0.01;
            }
        }
    }

    if (d < projRadius && depth < minDepth) {
        minDepth = depth;
        vec2 n2 = dVec / projRadius;
        float z = sqrt(max(0.0, 1.0 - dot(n2, n2)));
        vec3 normal = vec3(n2.x, n2.y, z);
        float diff = max(0.05, dot(normal, normalize(vec3(1,1,2))));
        float land = fbm(normal.xy * 3.0 + pos3D.x);
        vec3 pColor = mix(color * 0.3, color, smoothstep(0.4, 0.55, land)) * diff;
        if (hasAtmosphere) {
            float rim = pow(1.0 - max(0.0, dot(normal, vec3(0.0, 0.0, 1.0))), 3.0);
            pColor += vec3(0.4, 0.6, 1.0) * rim * 0.8;
        }
        if (hasAurora) {
            float aurora = pow(max(0.0, normal.y), 4.0) * fbm(normal.xy * 5.0 + uTime);
            pColor += vec3(0.2, 1.0, 0.5) * aurora * uAuroraIntensity;
        }
        outColor = mix(outColor, pColor, smoothstep(projRadius, projRadius - 0.005, d));
    }
}

void drawMoon(vec2 uv, vec3 pPos, float mOrbit, float mSpeed, float mSize, vec3 mColor, float camTilt, float camDist, inout float minDepth, inout vec3 outColor) {
    float mt = mod(uTime * mSpeed, 62.83); // Stabilize speed with mod
    vec3 mPos = pPos + vec3(cos(mt)*mOrbit, 0.0, sin(mt)*mOrbit);
    
    vec2 screenPos = vec2(mPos.x, mPos.z * camTilt + mPos.y);
    float depth = mPos.z + camDist;
    float scale = 3.0 / depth;
    float projRadius = mSize * scale;
    
    vec2 dVec = uv - screenPos;
    float d = length(dVec);
    
    if (d < projRadius && depth < minDepth) {
        minDepth = depth;
        vec2 n2 = dVec / projRadius;
        float z = sqrt(max(0.0, 1.0 - dot(n2, n2)));
        vec3 normal = vec3(n2.x, n2.y, z);
        float diff = max(0.1, dot(normal, normalize(vec3(1,1,2))));
        outColor = mix(outColor, mColor * diff, smoothstep(projRadius, projRadius-0.005, d));
    }
}

void main() {
    vec2 baseUV = FlutterFragCoord().xy / uSize.y; 
    baseUV.x -= (uSize.x / uSize.y - 1.0) * 0.5; 
    baseUV -= vec2(0.5);

    vec2 sunPos = mix(vec2(0.0), vec2(-2.0), uFocusFactor);
    vec2 bgUV = applyLensing((baseUV / uZoom) - uOffset, sunPos);
    vec2 uv = (baseUV / uZoom) - uOffset;
    
    vec3 bgColor = vec3(0.001, 0.001, 0.003);
    float stars = step(0.998, hash(floor(bgUV * 250.0)));
    bgColor += vec3(0.8, 0.9, 1.0) * stars * (0.4 + 0.6 * sin(uTime + hash(bgUV)*20.0)) * uStarBrightness;
    
    vec3 sceneColor = bgColor;
    sceneColor += getSolarFire(uv, sunPos);

    float dSun = length(uv - sunPos);
    if (dSun < 0.12) {
        sceneColor = mix(sceneColor, vec3(1.0, 0.9, 0.6), smoothstep(0.12, 0.10, dSun));
        sceneColor += vec3(1.0, 0.5, 0.1) * exp(-dSun * 18.0) * uCoronaIntensity;
    }

    float minDepth = 9999.0;
    float t = mod(uTime * 0.4, 62.83); // Use mod to stabilize long-running sessions
    float camTilt = 0.4; float camDist = 5.0;
    
    // Planets & Moons
    vec3 mercuryPos = vec3(cos(t*4.1)*0.25, 0.0, sin(t*4.1)*0.25);
    drawPlanet(uv, mercuryPos, 0.012, vec3(0.6), uSelectedPlanetPos.z == 1.0, false, false, false, camTilt, camDist, minDepth, sceneColor);
    
    vec3 venusPos = vec3(cos(t*1.6)*0.35, 0.0, sin(t*1.6)*0.35);
    drawPlanet(uv, venusPos, 0.022, vec3(0.9, 0.7, 0.3), uSelectedPlanetPos.z == 2.0, false, true, false, camTilt, camDist, minDepth, sceneColor);
    
    vec3 earthPos = vec3(cos(t*1.0)*0.50, 0.0, sin(t*1.0)*0.50);
    drawPlanet(uv, earthPos, 0.028, vec3(0.2, 0.5, 0.9), uSelectedPlanetPos.z == 3.0, false, true, true, camTilt, camDist, minDepth, sceneColor);
    drawMoon(uv, earthPos, 0.06, 3.0, 0.006, vec3(0.8), camTilt, camDist, minDepth, sceneColor);
    
    vec3 marsPos = vec3(cos(t*0.53)*0.65, 0.0, sin(t*0.53)*0.65);
    drawPlanet(uv, marsPos, 0.020, vec3(0.8, 0.3, 0.1), uSelectedPlanetPos.z == 4.0, false, true, false, camTilt, camDist, minDepth, sceneColor);
    
    vec3 jupiterPos = vec3(cos(t*0.15)*0.90, 0.0, sin(t*0.15)*0.90);
    drawPlanet(uv, jupiterPos, 0.075, vec3(0.8, 0.7, 0.6), uSelectedPlanetPos.z == 5.0, false, true, true, camTilt, camDist, minDepth, sceneColor);
    
    vec3 saturnPos = vec3(cos(t*0.08)*1.25, 0.0, sin(t*0.08)*1.25);
    drawPlanet(uv, saturnPos, 0.065, vec3(0.9, 0.8, 0.5), uSelectedPlanetPos.z == 6.0, true, true, true, camTilt, camDist, minDepth, sceneColor);
    
    vec3 uranusPos = vec3(cos(t*0.04)*1.60, 0.0, sin(t*0.04)*1.60);
    drawPlanet(uv, uranusPos, 0.035, vec3(0.5, 0.8, 0.9), uSelectedPlanetPos.z == 7.0, false, true, false, camTilt, camDist, minDepth, sceneColor);
    
    vec3 neptunePos = vec3(cos(t*0.02)*1.90, 0.0, sin(t*0.02)*1.90);
    drawPlanet(uv, neptunePos, 0.033, vec3(0.2, 0.4, 0.8), uSelectedPlanetPos.z == 8.0, false, true, false, camTilt, camDist, minDepth, sceneColor);

    fragColor = vec4(pow(max(sceneColor, 0.0), vec3(1.0/2.2)), 1.0);
}
