#include <metal_stdlib>
using namespace metal;

// ============================================================
//  RemindersOrb — Shader  |  Give Zero
//
//  Hilo de luz paramétrico con morphing entre formas.
//  Cada forma representa un número de recordatorios (1–4).
//
//  Formas:
//    1 → pastilla alargada orgánica
//    2 → lemniscata de Bernoulli (figura-8)
//    3 → nudo trefoil
//    4 → rosa de 4 pétalos
//
//  Gradiente animado a lo largo del hilo:
//    #92A690 (salvia) → #F5DDC1 (skin) → #9395C6 (lavanda)
//
//  Parámetros tuneables:
//    · Velocidad de rotación: constante en t * N dentro de cada curva
//    · Velocidad del gradiente: gradTime += dt * N en RemindersRenderer
//    · Grosor del hilo: thick = 0.020 en el fragment
//    · Ciclos de color: cycles = 2.0 en threadGradient
// ============================================================

struct Uniforms {
    float  time;       // tiempo de animación (escalado, para movimiento lento)
    float  gradTime;   // tiempo del gradiente (real, para deslizamiento visible)
    float2 resolution;
    int    fromMode;   // forma origen del morph (0 = vacío)
    int    toMode;     // forma destino del morph (0 = vacío)
    float  morphT;     // progreso del morph [0..1]
    float  pad0;
};

struct VertexOut { float4 position [[position]]; };

vertex VertexOut reminders_vertex(uint vid [[vertex_id]]) {
    float2 pos[6] = {{-1,-1},{1,-1},{-1,1},{-1,1},{1,-1},{1,1}};
    VertexOut o; o.position = float4(pos[vid], 0, 1); return o;
}

// ─── Noise (solo para grain al final) ────────────────────────
static inline float hash21(float2 p) {
    return fract(sin(dot(p, float2(127.1, 311.7))) * 43758.5453123);
}
static inline float noise21(float2 p) {
    float2 i = floor(p), f = fract(p);
    float a=hash21(i), b=hash21(i+float2(1,0)),
          c=hash21(i+float2(0,1)), d=hash21(i+float2(1,1));
    float2 u=f*f*(3.0-2.0*f);
    return mix(a,b,u.x)+(c-a)*u.y*(1.0-u.x)+(d-b)*u.x*u.y;
}

// ─── Gradiente tricolor animado ───────────────────────────────
constant float3 kSalvia  = float3(0.573, 0.651, 0.565); // #92A690
constant float3 kSkin    = float3(0.961, 0.867, 0.757); // #F5DDC1
constant float3 kLavanda = float3(0.576, 0.584, 0.776); // #9395C6

static inline float3 threadGradient(float phase, float gradT) {
    float cycles = 2.0;   // ← nº de ciclos de color a lo largo del hilo
    float p = fract(phase * cycles - gradT);
    float3 col;
    if (p < 0.333)      col = mix(kSalvia,  kSkin,    p * 3.0);
    else if (p < 0.666) col = mix(kSkin,    kLavanda, (p - 0.333) * 3.0);
    else                col = mix(kLavanda, kSalvia,  (p - 0.666) * 3.0);
    return col;
}

static inline float easeInOut(float x) { return x*x*(3.0-2.0*x); }

// ─── Curvas paramétricas ──────────────────────────────────────

// 0: punto origen (el hilo colapsa aquí al aparecer/desaparecer)
static inline float2 curve0(float s, float t) {
    return float2(0.0, 0.0);
}

// 1: pastilla alargada orgánica (~2.2:1, imperfecta)
static inline float2 curve1(float s, float t) {
    float ax = 0.30 + 0.012 * sin(t * 0.13);
    float ay = 0.14 + 0.008 * sin(t * 0.17);
    float tilt = t * 0.050;   // ← velocidad de rotación modo 1
    float organic = 0.018 * sin(2.0 * s + t * 0.16)
                  + 0.009 * sin(3.0 * s - t * 0.11)
                  + 0.005 * sin(5.0 * s + t * 0.08);
    float r = 1.0 + organic;
    float x = ax * r * cos(s);
    float y = ay * r * sin(s);
    float cr = cos(tilt), sr = sin(tilt);
    return float2(cr*x - sr*y, sr*x + cr*y);
}

// 2: lemniscata de Bernoulli (figura-8)
static inline float2 curve2(float s, float t) {
    float a     = 0.30 + 0.025 * sin(t * 0.13);
    float twist = 0.12 * sin(t * 0.09);
    float ss    = s + twist * sin(s);
    float denom = 1.0 + sin(ss) * sin(ss);
    float x = a * cos(ss) / denom;
    float y = a * sin(ss) * cos(ss) / denom;
    float rot = t * 0.07;   // ← velocidad de rotación modo 2
    float cr = cos(rot), sr = sin(rot);
    return float2(cr*x - sr*y, sr*x + cr*y);
}

// 3: nudo trefoil
static inline float2 curve3(float s, float t) {
    float scale = 0.115 + 0.012 * sin(t * 0.11);
    float rot   = t * 0.055;   // ← velocidad de rotación modo 3
    float x0 = sin(s) + 2.0 * sin(2.0 * s);
    float y0 = cos(s) - 2.0 * cos(2.0 * s);
    float warp = 0.04 * sin(3.0*s + t * 0.16);
    x0 += warp; y0 += warp * 0.7;
    float cr = cos(rot), sr = sin(rot);
    return float2((cr*x0 - sr*y0)*scale, (sr*x0 + cr*y0)*scale);
}

// 4: rosa de 4 pétalos
static inline float2 curve4(float s, float t) {
    float scale   = 0.38 + 0.018 * sin(t * 0.10);
    float rot     = t * 0.045;   // ← velocidad de rotación modo 4
    float r       = cos(2.0 * s);
    float breathe = 1.0 + 0.04 * sin(t * 0.13 + s * 0.5);
    float x0 = r * cos(s) * breathe;
    float y0 = r * sin(s) * breathe;
    float cr = cos(rot), sr = sin(rot);
    return float2((cr*x0 - sr*y0)*scale, (sr*x0 + cr*y0)*scale);
}

static inline float2 curveForMode(int m, float s, float t) {
    if      (m <= 0) return curve0(s, t);
    else if (m == 1) return curve1(s, t);
    else if (m == 2) return curve2(s, t);
    else if (m == 3) return curve3(s, t);
    else             return curve4(s, t);
}

static inline float2 curveMorphed(float s, float t, int fM, int tM, float e) {
    return mix(curveForMode(fM, s, t), curveForMode(tM, s, t), e);
}

// ─── Distancia + fase (80 samples) ───────────────────────────
static inline float2 distAndPhase(float2 uv, float t,
                                   int fM, int tM, float e)
{
    const int   N     = 80;
    const float twoPi = 6.28318530;
    const float step  = twoPi / float(N);

    float  minD  = 1e9;
    float  bestP = 0.0;
    float2 prevQ = curveMorphed(0.0, t, fM, tM, e);

    for (int i = 1; i <= N; i++) {
        float  s = float(i) * step;
        float2 q = curveMorphed(s, t, fM, tM, e);
        float2 ab  = q - prevQ;
        float2 ap  = uv - prevQ;
        float  lsq = max(dot(ab, ab), 1e-8);
        float  h   = clamp(dot(ap, ab) / lsq, 0.0, 1.0);
        float  d   = length(ap - ab * h);
        if (d < minD) {
            minD  = d;
            bestP = (float(i-1) * step + h * step) / twoPi;
        }
        prevQ = q;
    }
    return float2(minD, bestP);
}

// ─── Fragment ─────────────────────────────────────────────────
fragment float4 reminders_fragment(VertexOut in [[stage_in]],
                                   constant Uniforms& u [[buffer(0)]])
{
    float2 res = max(u.resolution, float2(1.0));
    float2 uv  = in.position.xy / res - 0.5;
    uv.x *= res.x / res.y;

    float t      = u.time;
    float gradT  = u.gradTime;
    int   fM     = clamp(u.fromMode, 0, 4);
    int   tM     = clamp(u.toMode,   0, 4);
    float morphE = easeInOut(clamp(u.morphT, 0.0, 1.0));

    if (fM == 0 && tM == 0) return float4(0.0);

    float bulge = 1.0 + 0.18 * sin(morphE * 3.14159265);
    float breath= 1.0 + 0.08 * sin(t * 0.22);
    float thick = 0.020 * bulge * breath;   // ← grosor del hilo

    float2 dp    = distAndPhase(uv, t, fM, tM, morphE);
    float  dist  = dp.x;
    float  phase = dp.y;

    float core = smoothstep(thick, thick * 0.10, dist);
    if (core < 0.002) return float4(0.0);

    float3 col = threadGradient(phase, gradT);

    // Highlight de volumen (centro del hilo más brillante)
    float hi = smoothstep(thick, 0.0, dist);
    col = mix(col, float3(0.97, 0.96, 0.95), hi * 0.40);

    // Fade al aparecer/desaparecer desde modo 0
    float presence = 1.0;
    if (fM == 0) presence = morphE;
    if (tM == 0) presence = 1.0 - morphE;

    // Grain sutil
    float2 uv01 = in.position.xy / res;
    float grain = (noise21(uv01 * res * 1.5 + t * 0.10) - 0.5) * 0.007;
    col = clamp(col + grain, 0.0, 1.0);

    return float4(col, core * presence);
}
