//
//  RemindersRenderer.swift
//  RemindersOrb — Give Zero
//
//  Maneja el ciclo de render Metal y el morphing entre formas.
//
//  Uso:
//    renderer.orbCount = 2   // dispara morph automáticamente
//
//  El morphing usa un spring críticamente amortiguado (ω=6, ζ=1).
//  No requiere intervención externa — solo actualizar `orbCount`.
//

import MetalKit

final class RemindersRenderer: NSObject, MTKViewDelegate {

    // Debe coincidir byte a byte con el struct Uniforms del shader
    struct Uniforms {
        var time:       Float
        var gradTime:   Float
        var resolution: SIMD2<Float>
        var fromMode:   Int32
        var toMode:     Int32
        var morphT:     Float
        var pad0:       Float = 0
    }

    private let device:   MTLDevice
    private let queue:    MTLCommandQueue
    private let pipeline: MTLRenderPipelineState

    private var time:     Float  = 0
    private var gradTime: Float  = 0
    private var lastTime: Double = CACurrentMediaTime()

    private var fromMode: Int   = 0
    private var toMode:   Int   = 0
    private var morphT:   Float = 1.0
    private var morphVel: Float = 0.0

    /// Número de recordatorios activos (0–4).
    /// Asignar este valor dispara el morph hacia la nueva forma.
    var orbCount: Int = 0 {
        didSet {
            let target = max(0, min(4, orbCount))
            guard target != toMode else { return }
            fromMode = (morphT >= 1.0) ? toMode : fromMode
            toMode   = target
            morphT   = 0.0
            morphVel = 0.0
        }
    }

    init?(mtkView: MTKView) {
        guard
            let device = MTLCreateSystemDefaultDevice(),
            let queue  = device.makeCommandQueue(),
            let lib    = device.makeDefaultLibrary(),
            let vert   = lib.makeFunction(name: "reminders_vertex"),
            let frag   = lib.makeFunction(name: "reminders_fragment")
        else { return nil }

        self.device = device
        self.queue  = queue

        let desc = MTLRenderPipelineDescriptor()
        desc.vertexFunction   = vert
        desc.fragmentFunction = frag
        desc.colorAttachments[0].pixelFormat = mtkView.colorPixelFormat

        // Alpha blending para fondo transparente
        let att = desc.colorAttachments[0]!
        att.isBlendingEnabled           = true
        att.rgbBlendOperation           = .add
        att.alphaBlendOperation         = .add
        att.sourceRGBBlendFactor        = .sourceAlpha
        att.destinationRGBBlendFactor   = .oneMinusSourceAlpha
        att.sourceAlphaBlendFactor      = .one
        att.destinationAlphaBlendFactor = .oneMinusSourceAlpha

        do { pipeline = try device.makeRenderPipelineState(descriptor: desc) }
        catch { print("[RemindersRenderer] Pipeline error:", error); return nil }

        super.init()
        mtkView.device                   = device
        mtkView.framebufferOnly          = false
        mtkView.isPaused                 = false
        mtkView.enableSetNeedsDisplay    = false
        mtkView.preferredFramesPerSecond = 60
    }

    func mtkView(_ view: MTKView, drawableSizeWillChange size: CGSize) {}

    func draw(in view: MTKView) {
        guard
            let drawable = view.currentDrawable,
            let pass     = view.currentRenderPassDescriptor,
            let cmd      = queue.makeCommandBuffer(),
            let enc      = cmd.makeRenderCommandEncoder(descriptor: pass)
        else { return }

        pass.colorAttachments[0].clearColor  = MTLClearColorMake(0, 0, 0, 0)
        pass.colorAttachments[0].loadAction  = .clear
        pass.colorAttachments[0].storeAction = .store

        // Delta time
        let now = CACurrentMediaTime()
        let dt  = Float(min(now - lastTime, 1.0 / 30.0))
        lastTime = now
        time     += dt * 0.6  // tiempo lento para movimiento orgánico
        gradTime += dt        // tiempo real para el deslizamiento del gradiente

        // Spring críticamente amortiguado — ω=6, ζ=1
        // Duración efectiva del morph: ~0.8s
        if morphT < 1.0 {
            let omega: Float = 6.0
            let zeta:  Float = 1.0
            let f    = 1.0 + 2.0 * dt * zeta * omega
            let oo   = omega * omega
            let hoo  = dt * oo
            let hhoo = dt * hoo
            let det  = 1.0 / (f + hhoo)
            let x = morphT, v = morphVel
            morphT   = (f * x + dt * v + hhoo * 1.0) * det
            morphVel = (v + hoo * (1.0 - x)) * det
            if abs(1.0 - morphT) < 0.002 {
                morphT   = 1.0
                morphVel = 0.0
                fromMode = toMode
            }
        }

        var u = Uniforms(
            time:       time,
            gradTime:   gradTime,
            resolution: SIMD2(Float(view.drawableSize.width),
                              Float(view.drawableSize.height)),
            fromMode:   Int32(fromMode),
            toMode:     Int32(toMode),
            morphT:     morphT
        )

        enc.setRenderPipelineState(pipeline)
        enc.setFragmentBytes(&u, length: MemoryLayout<Uniforms>.stride, index: 0)
        enc.drawPrimitives(type: .triangle, vertexStart: 0, vertexCount: 6)
        enc.endEncoding()
        cmd.present(drawable)
        cmd.commit()
    }
}
