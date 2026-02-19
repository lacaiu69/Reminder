# RemindersOrb

Ícono animado de recordatorios para **Give Zero**. Hilo de luz paramétrico que cambia de forma según el número de recordatorios activos, con gradiente animado y morphing fluido entre estados.

---

## Integración

### 1. Agregar el paquete en Xcode

`File → Add Package Dependencies → Pegar URL del repo`

O en `Package.swift` de la app:

```swift
dependencies: [
    .package(url: "https://github.com/givezero/RemindersOrb", from: "1.0.0")
]
```

### 2. Usar la vista

```swift
import RemindersOrb

// En cualquier SwiftUI View:
RemindersOrb(count: reminderCount)
    .frame(width: 64, height: 64)
```

`count` acepta valores de `0` a `4`. El morph entre formas es automático — solo cambiar el valor.

---

## Formas

| count | Forma |
|-------|-------|
| 0 | Vacío (invisible) |
| 1 | Pastilla alargada orgánica |
| 2 | Lemniscata / figura-8 |
| 3 | Nudo trefoil |
| 4 | Rosa de 4 pétalos |

---

## Tuneable

Todos los parámetros están comentados en el código:

| Parámetro | Archivo | Variable |
|-----------|---------|----------|
| Velocidad de rotación por forma | `RemindersShader.metal` | `t * N` dentro de cada `curveN()` |
| Velocidad del gradiente | `RemindersRenderer.swift` | `gradTime += dt * N` |
| Grosor del hilo | `RemindersShader.metal` | `thick = 0.020` en el fragment |
| Ciclos de color | `RemindersShader.metal` | `cycles = 2.0` en `threadGradient()` |
| Velocidad del morph | `RemindersRenderer.swift` | `omega = 6.0` en el spring |

---

## Requisitos

- iOS 16+
- Swift 5.9+
- Metal (A7+, todos los dispositivos modernos)

---

## Estructura

```
RemindersOrb/
├── Package.swift
└── Sources/
    └── RemindersOrb/
        ├── RemindersOrb.swift       ← vista pública (SwiftUI)
        ├── RemindersRenderer.swift  ← lógica Metal + morphing
        └── Metal/
            └── RemindersShader.metal ← shader (curvas + gradiente)
```
