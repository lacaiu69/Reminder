//
//  RemindersOrb.swift
//  RemindersOrb — Give Zero
//
//  Vista pública. Único archivo que el integrador necesita usar.
//
//  ┌─────────────────────────────────────────────┐
//  │  USO                                        │
//  │                                             │
//  │  RemindersOrb(count: n)                     │
//  │    .frame(width: 64, height: 64)            │
//  │                                             │
//  │  count: Int  →  0 (vacío) … 4 (máximo)     │
//  │  El morph entre formas es automático.       │
//  └─────────────────────────────────────────────┘
//

import SwiftUI
import MetalKit

// ─── MTKView con retención fuerte del renderer ────────────────
// Evita que ARC libere el renderer mientras la vista existe.
final class _RemindersMTKView: MTKView {
    var strongDelegate: MTKViewDelegate?
}

// ─── UIViewRepresentable interno ─────────────────────────────
struct _RemindersMetalView: UIViewRepresentable {
    let count: Int

    func makeUIView(context: Context) -> _RemindersMTKView {
        let view = _RemindersMTKView()
        view.colorPixelFormat      = .bgra8Unorm
        view.framebufferOnly       = false
        view.isOpaque              = false
        view.backgroundColor       = .clear
        view.clearColor            = MTLClearColorMake(0, 0, 0, 0)
        view.layer.isOpaque        = false
        view.layer.backgroundColor = UIColor.clear.cgColor

        guard let renderer = RemindersRenderer(mtkView: view) else {
            assertionFailure("[RemindersOrb] No se pudo crear el renderer Metal.")
            return view
        }
        renderer.orbCount   = count
        view.delegate       = renderer
        view.strongDelegate = renderer
        return view
    }

    func updateUIView(_ uiView: _RemindersMTKView, context: Context) {
        (uiView.strongDelegate as? RemindersRenderer)?.orbCount = count
    }
}

// ─── Vista pública ────────────────────────────────────────────

/// Ícono animado de recordatorios — Give Zero.
///
/// Muestra un hilo de luz paramétrico que cambia de forma
/// según el número de recordatorios activos (0–4).
///
/// ```swift
/// RemindersOrb(count: reminderCount)
///     .frame(width: 64, height: 64)
/// ```
public struct RemindersOrb: View {

    /// Número de recordatorios activos. Rango: 0–4.
    /// Cambiar este valor dispara el morph automáticamente.
    public let count: Int

    public init(count: Int) {
        self.count = count
    }

    public var body: some View {
        _RemindersMetalView(count: count)
    }
}
